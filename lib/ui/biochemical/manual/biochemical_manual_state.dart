import 'package:ecare_health_flutter/ui/biochemical/manual/add_blood_lipid_page.dart';
import 'package:ecare_health_flutter/ui/biochemical/manual/add_ketone_page.dart';
import 'package:ecare_health_flutter/ui/biochemical/manual/add_uric_acid_page.dart';
import 'package:flutter/material.dart';

class BiochemicalManualState {
  BiochemicalManualState() {
    ///Initialize variables
  }

  int currentIndex = 0;
  List<Widget> pages = [
    AddBloodLipidPage(),
    AddUricAcidPage(),
    AddKetonePage(),
  ];
}
