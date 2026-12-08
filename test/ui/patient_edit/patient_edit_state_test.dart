import 'package:ecare_health_flutter/ui/patient_edit/patient_edit_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('同时有医院和科室时展示已绑定文案', () {
    final state = PatientEditState()
      ..hospitalName = '重庆市人民医院'
      ..deptName = '心内科';

    expect(state.boundHospitalDepartmentText, '已绑定重庆市人民医院 · 心内科');
  });

  test('历史数据仅有科室时保留科室展示', () {
    final state = PatientEditState()..deptName = '心内科';

    expect(state.boundHospitalDepartmentText, '心内科');
  });

  test('基本信息入口不显示住院床号', () {
    final state = PatientEditState()
      ..pageSource = 0
      ..codeType = '1';

    expect(state.shouldShowBedNum, isFalse);
  });

  test('扫码关联入口保留住院床号', () {
    final state = PatientEditState()
      ..pageSource = 1
      ..codeType = '1';

    expect(state.shouldShowBedNum, isTrue);
  });

  test('有医院科室时提供不含前缀的展示名称', () {
    final state = PatientEditState()
      ..hospitalName = '四川人民医院'
      ..deptName = '内分泌科';

    expect(state.hospitalDepartmentName, '四川人民医院 · 内分泌科');
  });

  test('未绑定科室时不展示医院科室区域', () {
    final state = PatientEditState();

    expect(state.hasBoundHospitalDepartment, isFalse);
  });
}
