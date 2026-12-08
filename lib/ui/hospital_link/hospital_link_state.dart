import 'package:flutter/material.dart';
import 'package:pull_to_refresh_flutter3/pull_to_refresh_flutter3.dart';

import 'hospital_link_models.dart';
import 'hospital_link_repository.dart';

class HospitalLinkState {
  final HospitalLinkRepository repository = HospitalLinkRepository();

  final RefreshController hospitalRefreshController = RefreshController();
  final RefreshController departmentRefreshController = RefreshController();

  final TextEditingController hospitalSearchController =
      TextEditingController();
  final TextEditingController departmentSearchController =
      TextEditingController();
  final TextEditingController mobileController = TextEditingController();
  final TextEditingController nameController = TextEditingController();
  final TextEditingController genderController = TextEditingController();
  final TextEditingController departmentTypeController =
      TextEditingController();
  final TextEditingController ageController = TextEditingController();
  final TextEditingController bedNoController = TextEditingController();
  final TextEditingController inpatientNoController = TextEditingController();

  final List<HospitalLinkHospital> hospitals = [];
  final List<HospitalLinkDepartment> departments = [];

  HospitalLinkHospital? selectedHospital;
  HospitalLinkDepartment? selectedDepartment;
  HospitalLinkFormData? formData;

  final List<String> genderList = ['男', '女'];

  bool loadingHospitals = false;
  bool loadingDepartments = false;
  bool hospitalSearched = false;
  bool departmentSearched = false;
}
