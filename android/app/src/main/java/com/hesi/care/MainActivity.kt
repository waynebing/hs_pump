package com.hesi.care;

import android.app.PendingIntent
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.nfc.NfcAdapter
import android.nfc.Tag
import android.os.Build
import android.os.Bundle
import android.util.Log
import androidx.core.app.ActivityCompat
import com.gyf.immersionbar.BarHide
import com.gyf.immersionbar.ImmersionBar
import com.hesi.care.ble.BleChannel
import com.hesi.care.ble.adapter.BiochemicalFactory
import com.hesi.care.ble.adapter.EaglenosCgmFactory
import com.hesi.care.ble.adapter.Libre2Factory
import com.hesi.care.ble.base.BluetoothManager
import com.hesi.care.logcat.LogUtils
import com.hesi.care.logcat.LogcatPluginImpl
import com.hesi.care.login.LoginChannel
import com.hesi.care.nfc.NfcChannel
import com.hesi.care.notification.NotificationChannel
import com.hesi.care.notification.BringToFrontChannel
import com.hesi.care.backdesktop.BackToDesktopChannel
import com.hesi.care.ble.platform.BlePlatformChannel
import com.hesi.care.ble.platform.CgmSdkBridgeChannel
import com.hesi.care.serialport.YaPeiMeasureManager
import com.hesi.care.service.AliveService
import com.hesi.ecare.ecare_health_flutter.R
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel


class MainActivity : FlutterActivity() {
    val TAG: String = "MainActivity"
    //NFC扫描CGM通道
    lateinit var nfcChannel: NfcChannel
    private var mNfcAdapter: NfcAdapter? = null
    private var mNfcRegistered = false
    //一键登录通道
    lateinit var loginChannel: LoginChannel
    //蓝牙通信通道
    lateinit var bleChannel: BleChannel
    private var blePlatformChannel: BlePlatformChannel? = null

    private val REQUEST_POST_NOTIFICATIONS = 1001
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        Log.e(TAG, "config flutter engine")
        LogcatPluginImpl(flutterEngine.dartExecutor.binaryMessenger, application)
        nfcChannel = NfcChannel(flutterEngine.dartExecutor.binaryMessenger, application)
        YaPeiMeasureManager.init(nfcChannel)

        loginChannel = LoginChannel(flutterEngine.dartExecutor.binaryMessenger, activity)
        // 一键登录预初始化延后到用户同意隐私政策后（见 Flutter PrivacySdkBootstrap）

        bleChannel = BleChannel(flutterEngine.dartExecutor.binaryMessenger, activity)

        val bluetoothManager = BluetoothManager.getInstance()
        bluetoothManager.init(activity, bleChannel)
        BluetoothManager.getInstance().addDeviceAdapter(BiochemicalFactory.create(bluetoothManager).build())
        BluetoothManager.getInstance().addDeviceAdapter(Libre2Factory.create(bluetoothManager).build())
        BluetoothManager.getInstance().addDeviceAdapter(EaglenosCgmFactory.create(bluetoothManager).build())

        val blePlatformMethod = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, BlePlatformChannel.METHOD_CHANNEL)
        val blePlatformEvent = EventChannel(flutterEngine.dartExecutor.binaryMessenger, BlePlatformChannel.EVENT_CHANNEL)
        blePlatformChannel = BlePlatformChannel(activity, blePlatformMethod, blePlatformEvent)
        CgmSdkBridgeChannel(
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CgmSdkBridgeChannel.METHOD_CHANNEL)
        )

        NotificationChannel(flutterEngine.dartExecutor.binaryMessenger, activity)
        BackToDesktopChannel(flutterEngine.dartExecutor.binaryMessenger, activity)
        BringToFrontChannel(flutterEngine.dartExecutor.binaryMessenger, activity)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.hesi.care/privacy_sdk"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "initJPush" -> {
                    ECareApplication.initJPushAfterPrivacyAccepted(application)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        // Android 14+ 部分相册：调起系统「选择更多照片」界面（与 READ_MEDIA_VISUAL_USER_SELECTED 配套）
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.hesi.care/partial_gallery"
        ).setMethodCallHandler { call, result ->
            if (call.method == "openUserSelectImagesForApp") {
                if (Build.VERSION.SDK_INT < 34) {
                    result.error("UNSUPPORTED", "Requires API 34+", null)
                    return@setMethodCallHandler
                }
                try {
                    // API 34+；与 android.provider.MediaStore#ACTION_USER_SELECT_IMAGES_FOR_APP 一致
                    val intent = Intent("android.provider.action.USER_SELECT_IMAGES_FOR_APP")
                    startActivity(intent)
                    result.success(true)
                } catch (e: Exception) {
                    Log.e(TAG, "openUserSelectImagesForApp failed", e)
                    result.error("OPEN_FAILED", e.message, null)
                }
            } else {
                result.notImplemented()
            }
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        when (requestCode) {
            REQUEST_POST_NOTIFICATIONS -> {
                if ((grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED)) {
                    initNotification()
                } else {
                    LogUtils.getInstance().log(TAG, "notification permission denied")
                }
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handlePushLaunchIntent(intent)
        ImmersionBar.with(this)
            .statusBarColor(R.color.color_eaedf4)//状态栏颜色，不写默认透明色
            .statusBarDarkFont(true)//状态栏字体是深色，不写默认为亮色
            .hideBar(BarHide.FLAG_HIDE_NAVIGATION_BAR)
            .init();
        initNfc()
    }

    private fun initNfc() {
        val nfcAdapter = NfcAdapter.getDefaultAdapter(this)
        if (nfcAdapter == null) {
            LogUtils.getInstance().log(TAG, "设备不支持 NFC")
        } else {
            LogUtils.getInstance().log(TAG, "设备支持 NFC, enable=" + nfcAdapter.isEnabled)
            mNfcAdapter = nfcAdapter
        }
    }

    override fun onResume() {
        super.onResume()
        registerNfc()
    }

    private fun registerNfc() {
        if (mNfcAdapter != null && !mNfcRegistered) {
            LogUtils.getInstance().log(TAG, "NFC enable foreground dispatch")
            val tech = IntentFilter(NfcAdapter.ACTION_TECH_DISCOVERED)
            val filters = arrayOf(tech)
            //添加 ACTION_TECH_DISCOVERED 能读取的NFC格式
            val techList =
                arrayOf(arrayOf("android.nfc.tech.NfcV", "android.nfc.tech.NdefFormatable"))
            val intent = Intent(this, javaClass).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
            val pIntent = PendingIntent.getActivity(this, 0, intent, PendingIntent.FLAG_MUTABLE)
            mNfcAdapter!!.enableForegroundDispatch(this, pIntent, filters, techList)
            mNfcRegistered = true
        }
    }

    override fun onPause() {
        super.onPause()
        unRegisterNfc()
    }

    private fun unRegisterNfc() {
        if (mNfcAdapter != null && mNfcRegistered) {
            LogUtils.getInstance().log(TAG, "NFC disable foreground dispatch");
            mNfcAdapter!!.disableForegroundDispatch(this);
            mNfcRegistered = false;
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handlePushLaunchIntent(intent)
        if (NfcAdapter.ACTION_TECH_DISCOVERED == intent.action) {
            LogUtils.getInstance().log(TAG, "onNewIntent, tech discovered")
            val nfcTag: Tag? = intent.getParcelableExtra(NfcAdapter.EXTRA_TAG)
            if (!YaPeiMeasureManager.getInstance().isComplete) {
                LogUtils.getInstance().log(TAG, "cgm process not complete")
                return
            }
            if(nfcTag != null){
                YaPeiMeasureManager.getInstance().nfcTag = nfcTag
                YaPeiMeasureManager.getInstance().readNfc(nfcTag)
            }
        }
    }

    private fun handlePushLaunchIntent(intent: Intent?) {
        if (intent == null) return
        val fromJPush = intent.hasExtra("cn.jpush.android.NOTIFICATION_ID")
                || intent.hasExtra("cn.jpush.android.EXTRA")
                || intent.hasExtra("JMessageExtra")
        if (fromJPush) {
            LogUtils.getInstance().log(TAG, "MainActivity launched from JPush notification")
        }
    }

    private fun initNotification() {
        val intent: Intent = Intent(this, AliveService::class.java)
        startForegroundService(intent)
    }
}