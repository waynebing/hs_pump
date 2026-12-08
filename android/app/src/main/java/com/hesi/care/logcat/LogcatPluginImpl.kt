package com.hesi.care.logcat

import android.content.Context
import com.hesi.care.basechannel.BaseChannel
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class LogcatPluginImpl(binaryMessenger: BinaryMessenger, applicationContext: Context) :
    BaseChannel(binaryMessenger, "logcat_plugin") {
    private var mContext = applicationContext

    init {
        LogUtils.init(binaryMessenger)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "init" -> {
                val params: Map<String, String> = call.arguments as Map<String, String>
                val rootDirPath = params["rootDir"]
                CrashHandler.instance.init(mContext, rootDirPath)
            }
        }
    }
}