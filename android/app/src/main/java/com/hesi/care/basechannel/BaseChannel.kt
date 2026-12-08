package com.hesi.care.basechannel

import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

abstract class BaseChannel(binaryMessenger: BinaryMessenger, channelName: String) : MethodChannel.MethodCallHandler {
    val TAG = javaClass.simpleName

    private var methodChannel: MethodChannel? = null

    //需要子类赋值
    var result: MethodChannel.Result? = null

    init {
        methodChannel = MethodChannel(binaryMessenger, channelName)
        methodChannel!!.setMethodCallHandler(this)
    }

    fun cancelHandler() {
        if (methodChannel != null) methodChannel!!.setMethodCallHandler(null)
    }

    fun covertResult(code: Int) {
        result!!.success(code)
    }

    fun covertResult(data: String?) {
        result!!.success(data)
    }

    fun covertResult(data: Boolean) {
        result!!.success(data)
    }
}