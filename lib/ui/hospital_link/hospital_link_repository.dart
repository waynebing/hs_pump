import 'package:ecare_health_flutter/api/net_url.dart';
import 'package:ecare_health_flutter/common_plugin/net/net_util.dart';
import 'package:ecare_health_flutter/common_plugin/net/result_bean.dart';

import 'hospital_link_models.dart';

class HospitalLinkRepository {
  final List<InHospitalDeptNode> _nodes = [];
  final Map<String, List<InHospitalDeptNode>> _childrenByParentId = {};

  Future<void> preload() async {
    await _ensureLoaded();
  }

  Future<List<HospitalLinkHospital>> searchHospitals(String keyword) async {
    final text = keyword.trim();
    if (text.isEmpty) {
      return [];
    }
    await _ensureLoaded();
    return _nodes
        .where((node) => node.level == 2 && node.name.contains(text))
        .map(
          (node) => HospitalLinkHospital(
            id: node.id,
            name: node.name,
            node: node,
          ),
        )
        .toList();
  }

  Future<List<HospitalLinkDepartment>> searchDepartments({
    required String hospitalId,
    required String keyword,
  }) async {
    if (hospitalId.isEmpty) {
      return [];
    }
    await _ensureLoaded();
    final descendants = _collectDescendants(hospitalId);
    return filterDepartmentNodes(descendants, keyword)
        .map(
          (node) => HospitalLinkDepartment(
            id: node.id,
            hospitalId: hospitalId,
            name: node.name,
            node: node,
          ),
        )
        .toList();
  }

  Future<void> _ensureLoaded() async {
    if (_nodes.isNotEmpty) {
      return;
    }
    final ResultBean result = await HttpManager().get(
      CommonNetUrl.inHospitalDeptList,
      baseKey: HttpManager.baseInHospitalDioKey,
    );
    if (!result.isSuccess()) {
      throw Exception(result.message ?? '获取医院科室失败');
    }
    final content = result.content;
    if (content is! List) {
      throw Exception('医院科室数据格式不正确');
    }
    _nodes
      ..clear()
      ..addAll(
        content
            .whereType<Map>()
            .map((item) => InHospitalDeptNode.fromJson(
                  Map<String, dynamic>.from(item),
                ))
            .where((node) => node.id.isNotEmpty && node.name.isNotEmpty),
      );
    _rebuildChildrenIndex();
  }

  void _rebuildChildrenIndex() {
    _childrenByParentId.clear();
    for (final node in _nodes) {
      final children = _childrenByParentId[node.parentId] ?? [];
      children.add(node);
      _childrenByParentId[node.parentId] = children;
    }
  }

  List<InHospitalDeptNode> _collectDescendants(String parentId) {
    final result = <InHospitalDeptNode>[];
    final queue = List<InHospitalDeptNode>.from(
      _childrenByParentId[parentId] ?? const [],
    );
    while (queue.isNotEmpty) {
      final node = queue.removeAt(0);
      result.add(node);
      queue.addAll(_childrenByParentId[node.id] ?? const []);
    }
    return result;
  }
}

Iterable<InHospitalDeptNode> filterDepartmentNodes(
  Iterable<InHospitalDeptNode> nodes,
  String keyword,
) {
  final text = keyword.trim();
  if (text.isEmpty) {
    return nodes;
  }
  return nodes.where((node) => node.name.contains(text));
}
