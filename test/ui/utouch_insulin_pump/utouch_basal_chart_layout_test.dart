import 'package:ecare_health_flutter/ui/utouch_insulin_pump/basal_setting/utouch_basal_chart_layout.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UtouchBasalChartLayout', () {
    test('24段分页每页6段时宽度之和不超过容器，避免右侧溢出约13px', () {
      const totalWidth = 311.0;
      const minSegmentWidth = 54.0;
      final flexMinutes = List<int>.filled(6, 60);

      final widths = UtouchBasalChartLayout.segmentDisplayWidths(
        totalWidth: totalWidth,
        flexMinutes: flexMinutes,
        minSegmentWidth: minSegmentWidth,
      );

      expect(widths, hasLength(6));
      expect(
        UtouchBasalChartLayout.contentWidth(widths),
        closeTo(totalWidth, 0.001),
      );
      expect(
        UtouchBasalChartLayout.contentWidth(widths),
        lessThanOrEqualTo(totalWidth),
      );
      for (final width in widths) {
        expect(width, closeTo(totalWidth / 6, 0.5));
      }
    });

    test('容器足够宽时仍遵守最小段宽', () {
      const totalWidth = 400.0;
      const minSegmentWidth = 54.0;
      final widths = UtouchBasalChartLayout.segmentDisplayWidths(
        totalWidth: totalWidth,
        flexMinutes: const [60, 60, 60],
        minSegmentWidth: minSegmentWidth,
      );

      expect(UtouchBasalChartLayout.contentWidth(widths), closeTo(totalWidth, 0.001));
      for (final width in widths) {
        expect(width, greaterThanOrEqualTo(minSegmentWidth));
      }
    });
  });
}
