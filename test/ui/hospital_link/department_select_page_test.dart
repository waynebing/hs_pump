import 'package:ecare_health_flutter/ui/hospital_link/department_select_page.dart';
import 'package:ecare_health_flutter/ui/hospital_link/hospital_link_logic.dart';
import 'package:ecare_health_flutter/ui/hospital_link/hospital_link_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  setUp(() {
    Get.testMode = true;
  });

  tearDown(Get.reset);

  testWidgets('进入科室页自动加载并显示统一空状态', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(750, 1624);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final logic = _TrackingHospitalLinkLogic();
    Get.put<HospitalLinkLogic>(logic);
    logic.state.selectedHospital = const HospitalLinkHospital(
      id: 'h1',
      name: '测试医院',
      node: InHospitalDeptNode(
        id: 'h1',
        parentId: '',
        name: '测试医院',
        level: 2,
      ),
    );

    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (BuildContext context, Widget? child) {
          return const GetMaterialApp(home: DepartmentSelectPage());
        },
      ),
    );
    await tester.pump();

    expect(logic.loadDepartmentsCount, 1);
    expect(find.text('暂无科室'), findsOneWidget);
  });
}

class _TrackingHospitalLinkLogic extends HospitalLinkLogic {
  int loadDepartmentsCount = 0;

  @override
  Future<void> loadDepartments({required bool refresh}) async {
    loadDepartmentsCount++;
  }
}
