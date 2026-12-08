import 'package:dio/dio.dart';
import 'package:ecare_health_flutter/common_plugin/net/net_util.dart';
import 'package:ecare_health_flutter/ui/hospital_link/hospital_link_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Dio dio;
  late int requestCount;

  setUp(() {
    requestCount = 0;
    final httpManager = HttpManager();
    httpManager.setBaseUrl(
      'https://hospital-link.test',
      baseKey: HttpManager.baseInHospitalDioKey,
    );
    dio = httpManager.getDio(HttpManager.baseInHospitalDioKey);
    dio.interceptors
      ..clear()
      ..add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requestCount++;
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'status': 'Success',
                  'code': '200',
                  'message': 'success',
                  'content': const [
                    {'id': 'h1', 'pId': '', 'name': '测试医院', 'level': 2},
                    {'id': 'd1', 'pId': 'h1', 'name': '内分泌科', 'level': 3},
                    {'id': 'd2', 'pId': 'h1', 'name': '营养科', 'level': 3},
                    {'id': 'h2', 'pId': '', 'name': '其他医院', 'level': 2},
                    {'id': 'd3', 'pId': 'h2', 'name': '外科', 'level': 3},
                  ],
                },
              ),
            );
          },
        ),
      );
  });

  tearDown(() {
    dio.interceptors.clear();
  });

  test('空白关键字返回所选医院全部科室', () async {
    final departments = await HospitalLinkRepository().searchDepartments(
      hospitalId: 'h1',
      keyword: '   ',
    );

    expect(
      departments.map((department) => department.name).toList(),
      ['内分泌科', '营养科'],
    );
    expect(requestCount, 1);
  });

  test('非空关键字仅返回所选医院内名称匹配的科室', () async {
    final departments = await HospitalLinkRepository().searchDepartments(
      hospitalId: 'h1',
      keyword: '内分泌',
    );

    expect(
      departments.map((department) => department.name).toList(),
      ['内分泌科'],
    );
    expect(requestCount, 1);
  });

  test('医院为空时不加载科室数据', () async {
    final departments = await HospitalLinkRepository().searchDepartments(
      hospitalId: '',
      keyword: '',
    );

    expect(departments, isEmpty);
    expect(requestCount, 0);
  });
}
