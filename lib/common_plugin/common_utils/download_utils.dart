import 'dart:async';
import '../net/net_util.dart';
import '../net/result_bean.dart';

class DownloadUtils {
  static Future<ResultBean> downloadFile({
    required fileUrl,
    required downloadPath,
    fullUrl,
    params,
    option,
    onReceiveProgress,
  }) async {
    return await HttpManager().download(
      fileUrl,
      fullUrl: fullUrl,
      params: params,
      downLoadPath: downloadPath,
      option: option,
      onReceiveProgress:onReceiveProgress
    );
  }
}
