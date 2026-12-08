package com.hesi.care.nfc

import android.content.Context
import android.util.Log
import com.google.gson.Gson
import com.hesi.care.basechannel.BaseChannel
import com.hesi.care.common.Constants
import com.hesi.care.serialport.YaPeiMeasureManager
import io.flutter.plugin.common.BasicMessageChannel
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StringCodec

class NfcChannel(binaryMessenger: BinaryMessenger, applicationContext: Context) :
    BaseChannel(binaryMessenger, "nfc_data") {

    private val _nfcActivateFuncName = "activate_sensor"
    private val _nfcReadInfoFuncName = "read_sensor_info"
    private val _nfcReadGlucoseFuncName = "read_sensor_glucose"
    private val _nfcCloseScanFuncName = "close_sensor_scan"
    private val _nfcEnableStreaming = "enableStreaming"
    private var methodResult: MethodChannel.Result? = null
    private var _binaryMessenger: BinaryMessenger = binaryMessenger

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        methodResult = result
        println("onMethodCall=>${call.method}")

        when (call.method) {
            _nfcActivateFuncName -> {
                val params: Map<String, Int> = call.arguments as Map<String, Int>
                val sensorType = params["sensorType"]
                activateSensor(sensorType)
            }
            _nfcReadInfoFuncName -> {
                readSensorInfo()
            }
            _nfcReadGlucoseFuncName -> {
                val params: Map<String, Int> = call.arguments as Map<String, Int>
                val offsetTime = params["offsetTime"]
                val number = params["number"]
                readSensorGlucose(offsetTime,number)
            }
            _nfcCloseScanFuncName -> {
                closeNFC()
            }
            _nfcEnableStreaming -> {
                enableLibre2BleStream()
            }
        }

    }

    private fun activateSensor(sensorType:Int?) {
        YaPeiMeasureManager.getInstance().activateLibre(sensorType?:Constants.SENSOR_TYPE_LIBREH);
    }

    private fun readSensorInfo() {
        YaPeiMeasureManager.getInstance().readLibreNfc();
    }

    private fun readSensorGlucose(offsetTime:Int?, number: Int?) {
        YaPeiMeasureManager.getInstance().readLibreCgmGlu(offsetTime?:0,number?:0);
    }

    private fun closeNFC() {
        YaPeiMeasureManager.getInstance().closeNFC();
    }

    private fun enableLibre2BleStream() {
        YaPeiMeasureManager.getInstance().enableLibre2BleStream();
    }

    //主动将进度发送给flutter
    fun send(msg: String) {
        val basicMessageChannel = BasicMessageChannel(
            _binaryMessenger, "nfc_info", StringCodec.INSTANCE)
        basicMessageChannel.send(msg)
    }

    //主动将进度发送给flutter
    fun result(msg: String) {
        try {
            methodResult?.success(msg)
        } catch (e: Exception){
            Log.e(TAG, "methodResult error = $e")
        }

    }
}