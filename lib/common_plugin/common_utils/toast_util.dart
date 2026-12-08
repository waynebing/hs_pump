import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';

class ToastUtil{

  static void showToast(String msg, {Toast length = Toast.LENGTH_SHORT}){
    if (msg.trim().isEmpty) return;
    Fluttertoast.showToast(
        msg: msg,
        toastLength: length,
        gravity: ToastGravity.CENTER,
        timeInSecForIosWeb: 1,
        backgroundColor: Colors.black26,
        textColor: Colors.white,
        fontSize: 16.0
    );
  }
}