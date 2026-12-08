import 'package:cached_network_image/cached_network_image.dart';
import 'package:ecare_health_flutter/constants/common_color.dart';
import 'package:ecare_health_flutter/constants/img_config.dart';
import 'package:ecare_health_flutter/ui/image_viewer/image_viewer_view.dart';
import 'package:ecare_health_flutter/utils/custom_cache_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'history_report_logic.dart';
import 'history_report_state.dart';

class HistoryReportPage extends StatefulWidget {
  HistoryReportPage({Key? key}) : super(key: key);

  @override
  _HistoryReportState createState() {
    return _HistoryReportState();
  }
}

class _HistoryReportState extends State<HistoryReportPage>
    with AutomaticKeepAliveClientMixin {
  final HistoryReportLogic logic = Get.put(HistoryReportLogic());
  final HistoryReportState state = Get.find<HistoryReportLogic>().state;

  @override
  Widget build(BuildContext context) {
    logic.setContext(context);
    return GetBuilder<HistoryReportLogic>(builder: (logic) {
      return Container(
        color: Colors.white,
        alignment: Alignment.topCenter,
        child: (state.imageUrl == null || (state.imageUrl ?? '').isEmpty || state.showEmpty)
            ? _emptyView()
            : _buildImageView(),
      );
    });
  }

  Widget _buildImageView() {
    return InkWell(
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      onTap: (){
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ImageViewerPage(
              imageUrl: state.imageUrl,
            ),
          ),
        );
      },
      child: Column(
        children: [
          SizedBox(
            height: 40.w,
          ),
          Expanded(
            child: CachedNetworkImage(
              alignment: Alignment.topCenter,
              imageUrl: state.imageUrl ?? '',
              cacheManager: CustomCacheManager.instance,
              errorListener: (error) {
                state.showEmpty = true;
                state.reportTip = '无CGM报告';
                logic.update();
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(height: 150.w),
        Image.asset(
          ImageConfig.glucose_empty,
          width: 80.w,
          height: 80.w,
        ),
        SizedBox(height: 10.w),
        Text(
          state.reportTip,
          style: TextStyle(
              fontSize: CommonTextStyles.TEXT_SIZE_16, color: COLOR_878787),
        )
      ],
    );
  }

  @override
  bool get wantKeepAlive => true;
}
