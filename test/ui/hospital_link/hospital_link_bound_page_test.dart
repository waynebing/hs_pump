import 'package:ecare_health_flutter/ui/hospital_link/hospital_link_bound_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('有医生时展示医院科室医生三行', () {
    const info = HospitalLinkBoundInfo(
      hospitalName: '测试医院',
      departmentName: '内分泌科',
      doctorName: '王医生',
    );

    final labels = info.visibleItems.map((e) => e.label).toList();
    expect(labels, ['医院', '科室', '医生']);
    expect(info.isBound, isTrue);
  });

  test('无医生时只展示医院和科室两行', () {
    const info = HospitalLinkBoundInfo(
      hospitalName: '测试医院',
      departmentName: '内分泌科',
      doctorName: '',
    );

    final labels = info.visibleItems.map((e) => e.label).toList();
    expect(labels, ['医院', '科室']);
    expect(info.isBound, isTrue);
  });

  test('医院和科室都为空时视为未绑定', () {
    const info = HospitalLinkBoundInfo(
      doctorName: '王医生',
    );
    expect(info.isBound, isFalse);
    expect(info.visibleItems.map((e) => e.label).toList(), ['医生']);
  });
}
