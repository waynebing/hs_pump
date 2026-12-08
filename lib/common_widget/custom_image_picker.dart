import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:ecare_health_flutter/common_plugin/common_utils/toast_util.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/logcat/log_util.dart';
import 'package:ecare_health_flutter/utils/permission_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get_core/src/get_main.dart';
import 'package:get/get_navigation/src/extension_navigation.dart';
import 'package:photo_manager/photo_manager.dart' as photoManager;
import 'package:permission_handler/permission_handler.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:path/path.dart' as path;

// 全局缩略图缓存
final Map<String, Uint8List?> globalThumbnailCache = {};

/// Android 14+ 部分相册：调起 [MediaStore.ACTION_USER_SELECT_IMAGES_FOR_APP]（与 MainActivity 一致）
const MethodChannel _kPartialGalleryChannel =
    MethodChannel('com.hesi.care/partial_gallery');

/// 本页只加载图片；默认 [photoManager.PermissionRequestOption] 使用 [photoManager.RequestType.common]（图+视频），
/// Android 14 上 [PhotoManager.getPermissionState] 会合并图/视频结果，易出现「图片已始终允许仍报 limited」。
const photoManager.PermissionRequestOption _kImageOnlyPermissionRequestOption =
    photoManager.PermissionRequestOption(
  androidPermission: photoManager.AndroidPermission(
    type: photoManager.RequestType.image,
    mediaLocation: false,
  ),
);

// 与参考图一致的局部访问提示 / 加号格色值
const Color _kPartialHintBannerBg = Color(0xFFFFF9E6);
const Color _kPartialHintContent = Color(0xFFA66B29);
const Color _kAddMoreCellBg = Color(0xFFF7F7F7);

class CustomImagePicker extends StatefulWidget {
  /// 本次最多可选张数（由调用方按「已选张数」扣减后传入）。
  final int maxSelectionCount;

  const CustomImagePicker({
    super.key,
    this.maxSelectionCount = 10,
  });

  @override
  State<CustomImagePicker> createState() => CustomImagePickerState();
}

// 图片选择类
class CustomImagePickerState extends State<CustomImagePicker> with WidgetsBindingObserver {
  static const String TAG = 'CustomImagePicker';
  // 滚动控制器
  late ScrollController scrollController;
  // 所有图片
  List<photoManager.AssetEntity> allImages = [];
  // 已选择的图片
  final Set<String> selectedImageIds = {};
  // 是否正在加载图片
  bool isLoading = false;
  // 是否正在加载更多
  bool isLoadingMore = false;
  // 当前页
  int currentPage = 0;
  // 分页大小
  static const int pageSize = 50;
  int get maxSelectionCount => widget.maxSelectionCount;
  // 是否原图
  bool isOriginal = false;
  /// 相册权限（photo_manager），用于 Limited / 部分访问提示（iOS 与 Android 14+ 均可能为 limited）。
  photoManager.PermissionState? _galleryPermissionState;
  /// 当前已加载批次是否可能还有下一页（避免错误的滚动条件导致无法加载更多）。
  bool _mayHaveMore = true;
  /// 用户在权限弹窗中点了「去设置」：从设置返回后走一次完整 [initGallery]，避免仅 [getPermissionState] 短暂未刷新而拉不到图。
  bool _expectGalleryInitAfterUserOpenedSettings = false;
  /// 用户点了自有权限说明弹窗的「取消」：避免从后台 [resumed] 时反复自动 [initGallery] 与弹窗死循环。
  bool _userDismissedAlbumTip = false;
  /// 本轮已进入相册页后是否已弹过「去设置」说明（与 [PermissionUtils.showGoToSettingsDialogOnce] 配合）。
  bool _albumSettingsPromptShown = false;
  Future<void>? _initGalleryFuture;
  /// Android 14+ 已从原生调起 [ACTION_USER_SELECT_IMAGES_FOR_APP]：从系统界面返回后刷新列表。
  bool _expectRefreshAfterAndroidUserSelect = false;
  /// 本次系统授权流程结束后，如果是「部分授权但未选图」，直接回到来源页。
  bool _closeAfterRequestedLimitedSelectionIfEmpty = false;
  /// 自动补选流程返回后，如果仍未选图，直接回到来源页。
  bool _closeAfterLimitedPickerReturnsEmpty = false;
  /// 自动拉起系统补选页期间隐藏转圈，避免路由返回时出现短暂 loading 闪烁。
  bool _hideLoadingIndicator = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    scrollController = ScrollController();
    initScrollListener();
    initGallery();
  }

  @override
  void dispose() {
    _expectGalleryInitAfterUserOpenedSettings = false;
    _userDismissedAlbumTip = false;
    _expectRefreshAfterAndroidUserSelect = false;
    _closeAfterRequestedLimitedSelectionIfEmpty = false;
    _closeAfterLimitedPickerReturnsEmpty = false;
    _hideLoadingIndicator = false;
    WidgetsBinding.instance.removeObserver(this);
    scrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state != AppLifecycleState.resumed || !mounted) return;
    if (_expectRefreshAfterAndroidUserSelect) {
      _expectRefreshAfterAndroidUserSelect = false;
      unawaited(_refreshGalleryAfterUserSelectMore());
      return;
    }
    // 从横幅/弹窗「去设置」返回：无论列表是否已有数据都要走完整初始化，否则权限从「部分」改为「全部」后
    // [_galleryPermissionState] 仍停留在 limited，顶部提示与首格加号不会消失。
    if (_expectGalleryInitAfterUserOpenedSettings) {
      _expectGalleryInitAfterUserOpenedSettings = false;
      _userDismissedAlbumTip = false;
      _albumSettingsPromptShown = false;
      unawaited(initGallery());
      return;
    }
    // 从后台/系统设置返回时：若列表仍为空则尝试补拉。
    // 无权限时不可再走 initGallery()：否则「关权限弹窗 → resumed」会再次 requestPermission
    // 并 showTipDialog，部分 Android 机会不停弹窗。
    if (allImages.isEmpty && !isLoading) {
      unawaited(_reloadAfterResumeIfGalleryPermitted());
    } else {
      // 列表已有数据时：用户在系统设置中把相册从「部分」改为「全部」后返回，需重新同步权限态并刷新网格。
      unawaited(_refreshGalleryPermissionStateOnResume());
    }
  }

  /// 从设置/后台返回：能静默拉列表则拉；否则在需要重新授权时（含 Android「每次询问」）再走 [initGallery]。
  Future<void> _reloadAfterResumeIfGalleryPermitted() async {
    if (!mounted) return;

    if (_userDismissedAlbumTip) return;

    bool needPermissionReprompt = false;
    bool shouldSilentLoad = false;

    try {
      final photoManager.PermissionState ps =
          await photoManager.PhotoManager.getPermissionState(
        requestOption: _kImageOnlyPermissionRequestOption,
      );
      _galleryPermissionState = ps;
      if (!mounted) return;

      if (!ps.hasAccess) {
        needPermissionReprompt = true;
      } else if (Platform.isAndroid) {
        final int sdkInt = (await DeviceInfoPlugin().androidInfo).version.sdkInt;
        // 「每次询问」等：photo_manager 可能仍 authorized，但 READ_MEDIA_IMAGES 本次未授权 → 不能静默 load
        final PermissionStatus photosSt = await Permission.photos.status;
        if (sdkInt >= 33 && !_isUsablePhotoPermission(photosSt)) {
          needPermissionReprompt = true;
        } else {
          shouldSilentLoad = true;
        }
      } else {
        shouldSilentLoad = true;
      }

      if (shouldSilentLoad) {
        setState(() => isLoading = true);
        await loadImages(page: 0, isRefresh: true);
      }
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: '从后台返回后刷新相册失败：$e');
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }

    if (!mounted || !needPermissionReprompt || allImages.isNotEmpty) {
      return;
    }
    if (_userDismissedAlbumTip || _albumSettingsPromptShown) {
      return;
    }
    await initGallery();
  }

  /// 网格已有数据时从后台返回：若「部分访问 / 全部访问」发生切换则刷新列表与 UI（含顶部提示、首格加号）。
  Future<void> _refreshGalleryPermissionStateOnResume() async {
    if (!mounted) return;
    try {
      final bool wasPartial = _isPartialGalleryAccess;
      await _syncPermissionStateFromPhotoManager();
      if (!mounted) return;
      if (wasPartial == _isPartialGalleryAccess) return;
      await loadImages(page: 0, isRefresh: true);
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: '从后台同步相册权限态失败：$e');
    }
  }

  /// 从系统「选择更多照片」返回后同步权限并重新拉取缩略图列表。
  Future<void> _refreshGalleryAfterUserSelectMore() async {
    if (!mounted) return;
    try {
      await _syncPermissionStateFromPhotoManager();
      await loadImages(page: 0, isRefresh: true);
      final bool shouldClose =
          _closeAfterLimitedPickerReturnsEmpty &&
          _shouldCloseAfterEmptyLimitedSelection();
      _closeAfterLimitedPickerReturnsEmpty = false;
      if (shouldClose) {
        if (mounted) Navigator.pop(context);
        return;
      }
      if (mounted) {
        setState(() {
          isLoading = false;
          _hideLoadingIndicator = false;
        });
      }
    } catch (e) {
      _closeAfterLimitedPickerReturnsEmpty = false;
      if (mounted) {
        setState(() {
          isLoading = false;
          _hideLoadingIndicator = false;
        });
      }
      LogUtil().logE(tag: TAG, msg: '补充选图返回后刷新相册失败：$e');
    }
  }

  /// 部分照片访问：Android 14+ 使用 [MediaStore.ACTION_USER_SELECT_IMAGES_FOR_APP]；
  /// 其余平台或失败时回退到 [PhotoManager.presentLimited]。
  Future<void> _presentLimitedLibraryPicker({
    bool closeIfEmptyOnReturn = false,
  }) async {
    _closeAfterLimitedPickerReturnsEmpty = false;
    if (Platform.isAndroid) {
      final int sdkInt = (await DeviceInfoPlugin().androidInfo).version.sdkInt;
      if (sdkInt >= 34) {
        try {
          _closeAfterLimitedPickerReturnsEmpty = closeIfEmptyOnReturn;
          await _kPartialGalleryChannel.invokeMethod('openUserSelectImagesForApp');
          _expectRefreshAfterAndroidUserSelect = true;
          return;
        } catch (e) {
          _closeAfterLimitedPickerReturnsEmpty = false;
          LogUtil().logE(tag: TAG, msg: 'openUserSelectImagesForApp 失败，回退 presentLimited：$e');
        }
      }
    }
    try {
      await photoManager.PhotoManager.presentLimited(
        type: photoManager.RequestType.image,
      );
      await _syncPermissionStateFromPhotoManager();
      await loadImages(page: 0, isRefresh: true);
      if (closeIfEmptyOnReturn && _shouldCloseAfterEmptyLimitedSelection()) {
        if (mounted) Navigator.pop(context);
        return;
      }
      if (mounted) {
        setState(() {
          isLoading = false;
          _hideLoadingIndicator = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          isLoading = false;
          _hideLoadingIndicator = false;
        });
      }
      LogUtil().logE(tag: TAG, msg: 'presentLimited 失败：$e');
    }
  }

  /// 仅「部分/所选」相册权限（[PermissionState.limited]），即 iOS 有限访问或 Android 14+ 未选「全部」。
  bool get _isPartialGalleryAccess {
    if (!Platform.isIOS && !Platform.isAndroid) return false;
    return _galleryPermissionState == photoManager.PermissionState.limited;
  }

  double get _gridItemSize => (ScreenUtil().screenWidth - 4.w) / 3;

  /// 跳转到应用设置，引导用户将相册改为「全部 / 始终允许」。
  Future<void> _openGalleryPermissionSettings() async {
    _expectGalleryInitAfterUserOpenedSettings = true;
    _userDismissedAlbumTip = false;
    _albumSettingsPromptShown = false;
    await openAppSettings();
  }

  Widget _buildPartialAccessHintBanner() {
    return Material(
      color: _kPartialHintBannerBg,
      child: InkWell(
        onTap: _openGalleryPermissionSettings,
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: _kPartialHintContent.withValues(alpha: 0.2), width: 0.5),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 16.w,
                height: 16.w,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: _kPartialHintContent,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '!',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11.w,
                    fontWeight: FontWeight.w700,
                    height: 1.0,
                  ),
                ),
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  '前往设置"始终允许"，选照片更便捷',
                  style: TextStyle(
                    fontSize: CommonTextStyles.TEXT_SIZE_14,
                    color: _kPartialHintContent,
                    height: 1.35,
                  ),
                ),
              ),
              Icon(Icons.chevron_right, size: 20.w, color: _kPartialHintContent),
            ],
          ),
        ),
      ),
    );
  }

  /// 在网格首格展示，调起与首次授权相同的选择/补充照片界面（[presentLimited] / 系统选图器）。
  Widget _buildAddMorePhotosCell() {
    return InkWell(
      onTap: _presentLimitedLibraryPicker,
      child: Container(
        width: _gridItemSize,
        height: _gridItemSize,
        color: _kAddMoreCellBg,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add, size: 36.w, color: COLOR_242424),
            SizedBox(height: 4.h),
            Text(
              '添加更多照片',
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: CommonTextStyles.TEXT_SIZE_12,
                color: const Color(0xFF666666),
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 初始化滚动监听
  void initScrollListener() {
    scrollController.addListener(() {
      if (!scrollController.hasClients) return;
      if (scrollController.position.pixels <
          scrollController.position.maxScrollExtent - 100) {
        return;
      }
      if (isLoadingMore || !_mayHaveMore) return;
      loadMoreImages();
    });
  }

  // 初始化相册
  Future<void> initGallery() async {
    if (_initGalleryFuture != null) {
      return _initGalleryFuture!;
    }
    final future = _runInitGallery();
    _initGalleryFuture = future;
    try {
      await future;
    } finally {
      if (identical(_initGalleryFuture, future)) {
        _initGalleryFuture = null;
      }
    }
  }

  Future<void> _runInitGallery() async {
    if (_userDismissedAlbumTip || _albumSettingsPromptShown) {
      if (mounted) {
        setState(() => isLoading = false);
      }
      return;
    }
    if (mounted) {
      setState(() {
        isLoading = true;
        _hideLoadingIndicator = false;
      });
    }
    final bool hasPermission = await requestPermission();
    if (!hasPermission) {
      if (mounted) {
        setState(() {
          isLoading = false;
          _hideLoadingIndicator = false;
        });
      }
      return;
    }
    await loadImages(page: 0, isRefresh: true);
    final bool shouldCloseAfterRequestedLimitedSelection =
        _closeAfterRequestedLimitedSelectionIfEmpty &&
        _shouldCloseAfterEmptyLimitedSelection();
    _closeAfterRequestedLimitedSelectionIfEmpty = false;
    if (shouldCloseAfterRequestedLimitedSelection) {
      if (mounted) {
        Navigator.pop(context);
      }
      return;
    }
    if (_shouldCloseAfterEmptyLimitedSelection()) {
      if (mounted) {
        setState(() => _hideLoadingIndicator = true);
      }
      await _presentLimitedLibraryPicker(closeIfEmptyOnReturn: true);
      return;
    }
    if (mounted) {
      setState(() {
        isLoading = false;
        _hideLoadingIndicator = false;
      });
    }
  }

  /// 仅查询 photo_manager 权限态（不弹系统框），并写入 [_galleryPermissionState]。
  Future<bool> _syncPermissionStateFromPhotoManager() async {
    final photoManager.PermissionState ps =
        await photoManager.PhotoManager.getPermissionState(
      requestOption: _kImageOnlyPermissionRequestOption,
    );
    _galleryPermissionState = ps;
    return ps.hasAccess;
  }

  bool _isUsablePhotoPermission(PermissionStatus status) {
    return status.isGranted || status.isLimited;
  }

  bool _shouldCloseAfterEmptyLimitedSelection() {
    return Platform.isAndroid &&
        _isPartialGalleryAccess &&
        allImages.isEmpty;
  }

  void _hideLoadingIfEmptyLimitedAccess() {
    if (!mounted || !_shouldCloseAfterEmptyLimitedSelection()) {
      return;
    }
    setState(() => _hideLoadingIndicator = true);
  }

  // 请求相册权限（与 photo_manager 对齐，才能识别 Android 14+ / iOS 的「仅所选照片」limited 状态）
  Future<bool> requestPermission() async {
    if (_userDismissedAlbumTip || _albumSettingsPromptShown) {
      return false;
    }
    _closeAfterRequestedLimitedSelectionIfEmpty = false;
    try {
      if (await _syncPermissionStateFromPhotoManager()) {
        if (Platform.isAndroid) {
          final int sdkInt = (await DeviceInfoPlugin().androidInfo).version.sdkInt;
          final PermissionStatus photosSt = await Permission.photos.status;
          if (sdkInt >= 33 && !_isUsablePhotoPermission(photosSt)) {
            // 与下方 Android 13+ 分支衔接，重新弹出系统授权（含「每次询问」）
          } else {
            _hideLoadingIfEmptyLimitedAccess();
            return true;
          }
        } else {
          return true;
        }
      }
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: 'PhotoManager.getPermissionState 失败：$e');
    }

    if (Platform.isAndroid) {
      final int sdkInt = (await DeviceInfoPlugin().androidInfo).version.sdkInt;
      if (sdkInt <= 32) {
        final PermissionRequestResult tipResult =
            await PermissionUtils.requestPermissionsWithTip([Permission.storage]);
        if (tipResult != PermissionRequestResult.granted) {
          if (tipResult == PermissionRequestResult.denied) {
            await _promptAlbumSettingsOnce();
          }
          return false;
        }
        try {
          if (await _syncPermissionStateFromPhotoManager()) {
            return true;
          }
        } catch (_) {}
      } else {
        // Android 13+：系统设置里打开的是 READ_MEDIA_IMAGES，与 [Permission.photos] 一致。
        PermissionStatus photosSt = await Permission.photos.status;
        final bool requestedByThisFlow = !_isUsablePhotoPermission(photosSt);
        if (requestedByThisFlow) {
          final PermissionRequestResult tipResult =
              await PermissionUtils.requestPermissionsWithTip(
                  [Permission.photos]);
          if (tipResult != PermissionRequestResult.granted) {
            if (tipResult == PermissionRequestResult.denied) {
              await _promptAlbumSettingsOnce();
            }
            return false;
          }
          photosSt = await Permission.photos.status;
        }
        if (_isUsablePhotoPermission(photosSt)) {
          _closeAfterRequestedLimitedSelectionIfEmpty = requestedByThisFlow;
          try {
            if (await _syncPermissionStateFromPhotoManager()) {
              _hideLoadingIfEmptyLimitedAccess();
              return true;
            }
          } catch (_) {}
          // 系统已授权读照片，photo_manager 状态偶发滞后：仍进入加载，由列表是否拉取成功决定
          return true;
        }
        // 用户已拒绝系统相册授权：不再走 PhotoManager.requestPermissionExtend，避免二次系统框 + 重复「去设置」。
        await _promptAlbumSettingsOnce();
        return false;
      }
    }

    // iOS：系统相册授权前先弹业务说明（与 Android 一致，满足上架要求）
    final PermissionRequestResult tipResult =
        await PermissionUtils.requestPermissionsWithTip([Permission.photos]);
    if (tipResult != PermissionRequestResult.granted) {
      if (tipResult == PermissionRequestResult.denied) {
        await _promptAlbumSettingsOnce();
      }
      return false;
    }
    try {
      final photoManager.PermissionState ps =
          await photoManager.PhotoManager.requestPermissionExtend(
        requestOption: _kImageOnlyPermissionRequestOption,
      );
      _galleryPermissionState = ps;
      if (ps.hasAccess) {
        return true;
      }
      await _promptAlbumSettingsOnce();
      return false;
    } catch (e) {
      LogUtil().logE(tag: TAG, msg: 'PhotoManager.requestPermissionExtend 失败：$e');
      return false;
    }
  }

  Future<void> _promptAlbumSettingsOnce() async {
    if (_albumSettingsPromptShown || _userDismissedAlbumTip || !mounted) {
      return;
    }
    _albumSettingsPromptShown = true;
    await PermissionUtils.promptGoToSettingsFor(
      PermissionSettingsKind.photos,
      onCancel: () {
        _userDismissedAlbumTip = true;
      },
      onOpenSettings: () {
        _expectGalleryInitAfterUserOpenedSettings = true;
        _userDismissedAlbumTip = false;
        _albumSettingsPromptShown = false;
      },
    );
  }

  // 加载图片
  Future<void> loadImages({required int page, required bool isRefresh}) async {
    // 是否刷新
    if (isRefresh) {
      currentPage = 0;
      allImages.clear();
      _mayHaveMore = true;
      if (!mounted) return;
    }
    // 是否正在加载更多
    if (isLoadingMore) return;
    if (mounted) {
      setState(() => isLoadingMore = true);
    }
    try {
      // 只加载宽/高至少100px的图片
      final filterOption = photoManager.FilterOption(
        sizeConstraint: const photoManager.SizeConstraint(minWidth: 100, minHeight: 100),
      );
      // 只加载图片（排除视频、音频等）
      final filterGroup = photoManager.FilterOptionGroup()
        ..setOption(photoManager.AssetType.image, filterOption);
      // onlyAll: 只取「全部/最近」根相册，避免误选只有少量资源的子相册导致列表异常偏少
      final assetPathList = await photoManager.PhotoManager.getAssetPathList(
        type: photoManager.RequestType.image,
        filterOption: filterGroup,
        hasAll: true,
        onlyAll: true,
      );

      if (assetPathList.isNotEmpty) {
        final photoManager.AssetPathEntity allImagesPath = assetPathList.first;
        // 从指定相册中分页加载图片
        final newImages = await allImagesPath.getAssetListPaged(
          page: page,
          size: pageSize,
        );
        // 按创建时间倒序排列
        newImages.sort((a, b) => b.createDateTime.compareTo(a.createDateTime));
        if (mounted) {
          setState(() {
            if (isRefresh) {
              // 替换为新数据
              allImages = newImages;
            } else {
              // 追加新数据
              allImages.addAll(newImages);
            }
            // 页码+1，为下一次加载做准备
            currentPage = page + 1;
            // 本批满页才可能还有下一页
            _mayHaveMore = newImages.length >= pageSize;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _mayHaveMore = false;
          });
        }
      }
    } catch (e) {
      ToastUtil.showToast('加载图片失败');
      LogUtil().logE(tag: TAG, msg: '加载图片失败：$e');
    } finally {
      if (mounted) {
        try {
          await _syncPermissionStateFromPhotoManager();
        } catch (_) {}
        setState(() => isLoadingMore = false);
      }
    }
  }

  // 加载更多图片
  Future<void> loadMoreImages() async {
    await loadImages(page: currentPage, isRefresh: false);
  }

  // 刷新图片列表
  Future<void> refreshImages() async {
    _userDismissedAlbumTip = false;
    if (allImages.isEmpty) {
      await initGallery();
    } else {
      await loadImages(page: 0, isRefresh: true);
    }
  }

  // 切换图片选中状态
  void toggleSelect(String imageId) {
    if (selectedImageIds.contains(imageId)) {
      selectedImageIds.remove(imageId);
    } else {
      if (selectedImageIds.length >= maxSelectionCount) {
        ToastUtil.showToast('最多只能选择$maxSelectionCount张图片');
        return;
      }
      selectedImageIds.add(imageId);
    }
    if (mounted) {
      setState(() {});
    }
  }

  // 切换原图选项
  void toggleOriginal(bool? value) {
    if (mounted) {
      setState(() {
        isOriginal = value ?? !isOriginal;
      });
    }
  }

  // 打开预览页面
  void openPreviewPage() {
    if (selectedImageIds.isEmpty) return;
    final selectedImages = allImages.where((img) => selectedImageIds.contains(img.id)).toList();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ImagePreviewPage(
          selectedImages: selectedImages,
          isOriginal: isOriginal,
          onOriginalChanged: toggleOriginal,
          onConfirm: confirmSelect,
        ),
      ),
    );
  }

  // 确定选择
  Future<void> confirmSelect() async {
    if (selectedImageIds.isEmpty) return;
    if (mounted) {
      setState(() => isLoading = true);
    }
    try {
      final List<Map<String, dynamic>> fileList = [];
      final selectedImages = allImages.where((img) => selectedImageIds.contains(img.id)).toList();
      for (final asset in selectedImages) {
        // 根据是否选择的原图处理图片
        final file = isOriginal ? await asset.originFile : await asset.file;
        if (file != null) {
          final String baseName = path.basename(file.path);
          final String? t = asset.title;
          final String displayName =
              (t != null && t.isNotEmpty) ? t : baseName;
          fileList.add({
            'path': file.path,
            'name': displayName,
            'size': asset.size,
            'width': asset.width,
            'height': asset.height,
            'isOriginal': isOriginal,
          });
        }
      }
      final result = {
        'type': 'image',
        'isOriginal': isOriginal,
        'files': fileList,
      };
      if (mounted) {
        Navigator.pop(context, result);
      }
    } catch (e) {
      ToastUtil.showToast('获取图片文件失败');
      LogUtil().logE(tag: TAG, msg: '获取图片文件失败：$e');
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  // 构建图片项
  Widget buildImageItem(photoManager.AssetEntity image) {
    final isSelected = selectedImageIds.contains(image.id);
    final itemKey = GlobalKey<ImageItemState>();
    return ImageItem(
      key: itemKey,
      image: image,
      itemSize: _gridItemSize,
      isSelected: isSelected,
      onTap: () => toggleSelect(image.id),
    );
  }

  // 图片选择主页面
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      // 顶部导航栏
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 1,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back,
            color: Colors.black
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          '选择图片',
          style: TextStyle(
            color: Colors.black,
            fontSize: CommonTextStyles.TEXT_SIZE_17,
            fontWeight: FontWeight.w500
          ),
        ),
        centerTitle: true
      ),
      body: isLoading
        ? (_hideLoadingIndicator
            ? const SizedBox.expand()
            : Center(child: CircularProgressIndicator()))
        : Column(
            children: [
              if (_isPartialGalleryAccess) _buildPartialAccessHintBanner(),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: refreshImages,
                  color: COLOR_PRIMARY,
                  child: (!_isPartialGalleryAccess && allImages.isEmpty)
                    // 无图片时（全量权限下列表为空；部分权限下会走下方网格，首格为「添加更多」）
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.photo_library,
                              color: Colors.grey,
                              size: 64.w
                            ),
                            SizedBox(height: 16.w),
                            Text(
                              '暂无图片',
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: CommonTextStyles.TEXT_SIZE_16
                              ),
                            ),
                          ],
                        ),
                      )
                    : GridView.builder(
                        // 滚到底部时触发加载更多
                        controller: scrollController,
                        // 列表始终可滚动，保证下拉刷新、滚动监听等功能正常
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.all(1.w),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          // 每行显示3列（九宫格）
                          crossAxisCount: 3,
                          // 列之间的间距
                          crossAxisSpacing: 1.w,
                          // 行之间的间距
                          mainAxisSpacing: 1.w,
                          // 图片项的宽高比为1:1（正方形）
                          childAspectRatio: 1.0,
                        ),
                        // 部分权限时 +1 为首格「添加更多」；末尾可选 +1 为加载中占位
                        itemCount: (_isPartialGalleryAccess ? 1 : 0) +
                            allImages.length +
                            (isLoadingMore ? 1 : 0),
                        itemBuilder: (context, index) {
                          final int leading = _isPartialGalleryAccess ? 1 : 0;
                          if (index < leading) {
                            return _buildAddMorePhotosCell();
                          }
                          final int imageIndex = index - leading;
                          if (imageIndex == allImages.length) {
                            return Center(
                              child: CircularProgressIndicator(strokeWidth: 1),
                            );
                          }
                          final image = allImages[imageIndex];
                          return buildImageItem(image);
                        },
                      ),
                ),
              ),
              // 底部操作栏（原图、预览、确定）
              Container(
                height: 60.h,
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    top: BorderSide(
                      color: Colors.grey.shade200, 
                      width: 0.5
                    )
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Radio<bool>(
                          value: true,
                          groupValue: isOriginal,
                          onChanged: toggleOriginal,
                          activeColor: COLOR_PRIMARY,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                          toggleable: true,
                        ),
                        Text(
                          '原图',
                          style: TextStyle(
                            color: isOriginal ? COLOR_PRIMARY : COLOR_242424,
                            fontSize: CommonTextStyles.TEXT_SIZE_16
                          ),
                        ),
                      ],
                    ),
                    TextButton(
                      onPressed: selectedImageIds.isEmpty ? null : openPreviewPage,
                      style: TextButton.styleFrom(
                        foregroundColor: selectedImageIds.isNotEmpty ? COLOR_PRIMARY : Colors.grey,
                        backgroundColor: Colors.transparent,
                        elevation: 0,
                        padding: EdgeInsets.symmetric(horizontal: 16.w),
                      ),
                      child: Text('预览', style: TextStyle(fontSize: CommonTextStyles.TEXT_SIZE_16)),
                    ),
                    TextButton(
                      onPressed: selectedImageIds.isEmpty ? null : confirmSelect,
                      style: TextButton.styleFrom(
                        foregroundColor: selectedImageIds.isNotEmpty ? COLOR_PRIMARY : Colors.grey,
                        backgroundColor: Colors.transparent,
                        elevation: 0,
                        padding: EdgeInsets.symmetric(horizontal: 16.w),
                      ),
                      child: Text(
                        '确定(${selectedImageIds.length}/$maxSelectionCount)',
                        style: TextStyle(fontSize: CommonTextStyles.TEXT_SIZE_16),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
    );
  }
}

// 单个图片类
class ImageItem extends StatefulWidget {
  final photoManager.AssetEntity image;
  final double itemSize;
  final bool isSelected;
  final VoidCallback onTap;

  const ImageItem({
    required Key key,
    required this.image,
    required this.itemSize,
    required this.isSelected,
    required this.onTap,
  }) : super(key: key);

  @override
  State<ImageItem> createState() => ImageItemState();
}

class ImageItemState extends State<ImageItem> {
  Uint8List? thumbnailData;

  @override
  void initState() {
    super.initState();
    loadThumbnail();
  }

  // 加载缩略图
  Future<void> loadThumbnail() async {
    if (globalThumbnailCache.containsKey(widget.image.id)) {
      setState(() {
        thumbnailData = globalThumbnailCache[widget.image.id];
      });
      return;
    }
    final thumbnailSize = photoManager.ThumbnailSize(widget.itemSize.toInt(), widget.itemSize.toInt());
    final data = await widget.image.thumbnailDataWithSize(
      thumbnailSize,
      quality: 80,
      format: photoManager.ThumbnailFormat.jpeg,
    );
    globalThumbnailCache[widget.image.id] = data;
    if (mounted) {
      setState(() {
        thumbnailData = data;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      child: RepaintBoundary(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (thumbnailData != null && thumbnailData!.isNotEmpty)
              Image.memory(
                thumbnailData!,
                fit: BoxFit.cover,
                width: widget.itemSize,
                height: widget.itemSize,
                gaplessPlayback: true,
                excludeFromSemantics: true,
              )
            else
              Container(
                color: Colors.grey[100],
                child: const Icon(Icons.broken_image, color: Colors.grey, size: 24),
              ),
            Positioned(
              top: 4.w,
              right: 4.w,
              child: Container(
                width: 24.w,
                height: 24.w,
                decoration: BoxDecoration(
                  color: widget.isSelected ? COLOR_PRIMARY : Colors.white.withOpacity(0.8),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.grey.shade300, width: 1),
                ),
                child: widget.isSelected
                    ? Icon(Icons.check, color: Colors.white, size: 16.w)
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// 图片预览类
class ImagePreviewPage extends StatefulWidget {
  final List<photoManager.AssetEntity> selectedImages;
  final bool isOriginal;
  final Function(bool) onOriginalChanged;
  final VoidCallback onConfirm;

  const ImagePreviewPage({
    super.key,
    required this.selectedImages,
    required this.isOriginal,
    required this.onOriginalChanged,
    required this.onConfirm,
  });

  @override
  State<ImagePreviewPage> createState() => ImagePreviewPageState();
}

class ImagePreviewPageState extends State<ImagePreviewPage> {
  int currentIndex = 0;
  late bool localIsOriginal;
  late PageController pageController;
  final Map<String, File?> previewCache = {};
  final Map<String, Uint8List?> previewThumbnailCache = {};

  @override
  void initState() {
    super.initState();
    localIsOriginal = widget.isOriginal;
    pageController = PageController(initialPage: currentIndex);
    preloadImages();
    preloadThumbnails();
  }

  @override
  void dispose() {
    pageController.dispose();
    previewCache.clear();
    previewThumbnailCache.clear();
    super.dispose();
  }

  // 预加载大图
  Future<void> preloadImages() async {
    for (final asset in widget.selectedImages) {
      if (!previewCache.containsKey(asset.id)) {
        final file = localIsOriginal ? await asset.originFile : await asset.file;
        previewCache[asset.id] = file;
      }
    }
  }

  // 预加载缩略图
  Future<void> preloadThumbnails() async {
    for (final asset in widget.selectedImages) {
      if (!previewThumbnailCache.containsKey(asset.id)) {
        final thumbnailData = await asset.thumbnailDataWithSize(
          const photoManager.ThumbnailSize(80, 80),
          quality: 80,
          format: photoManager.ThumbnailFormat.jpeg,
        );
        previewThumbnailCache[asset.id] = thumbnailData;
      }
    }
    if (mounted) {
      setState(() => {});
    }
  }

  // 切换原图
  void toggleOriginal(bool? value) {
    setState(() {
      localIsOriginal = value ?? !localIsOriginal;
      previewCache.clear();
      preloadImages();
    });
    widget.onOriginalChanged(localIsOriginal);
  }

  // 切换预览页当前图片
  void onThumbnailTap(int index) {
    setState(() => currentIndex = index);
    pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.ease,
    );
  }

  // 构建预览页缩略图项
  Widget buildPreviewThumbnail(photoManager.AssetEntity asset, int index) {
    final isCurrent = index == currentIndex;
    final thumbnailSize = 80.w;
    return GestureDetector(
      onTap: () => onThumbnailTap(index),
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: 4.w),
        width: thumbnailSize,
        height: thumbnailSize,
        decoration: BoxDecoration(
          border: Border.all(
            color: isCurrent ? COLOR_PRIMARY : Colors.transparent,
            width: 2.w,
          ),
          borderRadius: BorderRadius.circular(4.w),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(2.w),
          child: FutureBuilder<Uint8List?>(
            future: Future.value(previewThumbnailCache[asset.id]),
            builder: (context, snapshot) {
              if (snapshot.hasData && snapshot.data != null) {
                return Image.memory(
                  snapshot.data!,
                  fit: BoxFit.cover,
                  width: thumbnailSize,
                  height: thumbnailSize,
                );
              } else {
                return Container(
                  color: Colors.grey[800],
                  child: Center(
                    
                  ),
                );
              }
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.selectedImages.isEmpty) {
      Navigator.pop(context);
      return const Scaffold();
    }

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          '${currentIndex + 1}/${widget.selectedImages.length}',
          style: TextStyle(color: Colors.white, fontSize: CommonTextStyles.TEXT_SIZE_16),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // 大图
          Expanded(
            flex: 10,
            child: PageView.builder(
              controller: pageController,
              onPageChanged: (index) => setState(() => currentIndex = index),
              itemCount: widget.selectedImages.length,
              itemBuilder: (context, index) {
                final asset = widget.selectedImages[index];
                return FutureBuilder<File?>(
                  future: previewCache.containsKey(asset.id)
                      ? Future.value(previewCache[asset.id])
                      : (localIsOriginal ? asset.originFile : asset.file),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.done && snapshot.hasData) {
                      return Center(
                        child: InteractiveViewer(
                          minScale: 1.0,
                          maxScale: 3.0,
                          child: Image.file(
                            snapshot.data!,
                            fit: BoxFit.contain,
                            gaplessPlayback: true,
                          ),
                        ),
                      );
                    } else {
                      return Center();
                    }
                  },
                );
              },
            ),
          ),
          // 缩略图
          if (widget.selectedImages.length > 1)
            Container(
              height: 80.w,
              padding: EdgeInsets.symmetric(vertical: 4.h),
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: widget.selectedImages.length,
                itemBuilder: (context, index) {
                  final asset = widget.selectedImages[index];
                  return buildPreviewThumbnail(asset, index);
                },
              ),
            ),
          Container(
            height: 60.h,
            color: Colors.black.withOpacity(0.8),
            padding: EdgeInsets.symmetric(horizontal: 16.w),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Radio<bool>(
                      value: true,
                      groupValue: localIsOriginal,
                      onChanged: toggleOriginal,
                      activeColor: Colors.white,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      toggleable: true,
                    ),
                    Text(
                      '原图',
                      style: TextStyle(color: Colors.white, fontSize: CommonTextStyles.TEXT_SIZE_16),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: widget.onConfirm,
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: Colors.transparent,
                    elevation: 0,
                    padding: EdgeInsets.symmetric(horizontal: 16.w),
                  ),
                  child: Text('确定', style: TextStyle(fontSize: CommonTextStyles.TEXT_SIZE_16)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
