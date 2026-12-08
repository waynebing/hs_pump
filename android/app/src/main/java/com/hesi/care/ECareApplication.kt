package com.hesi.care

import android.app.Application
import android.content.pm.ApplicationInfo
import android.util.Log
import cn.jpush.android.api.JPushInterface

/**
 * 合规：不在 Application 启动时初始化极光。
 * 须等用户同意隐私政策后，由 Flutter [JPushManager.init] / 显式 [initJPushAfterPrivacyAccepted] 再初始化。
 */
class ECareApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        // 仅设置 debug，不在此调用 JPushInterface.init。
        val debug = (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
        JPushInterface.setDebugMode(debug)
        Log.i(TAG, "JPush deferred until privacy accepted")
    }

    companion object {
        private const val TAG = "ECareApplication"
        @Volatile
        private var jpushInited = false

        /** 同意隐私后可再次调用（幂等）。 */
        @JvmStatic
        fun initJPushAfterPrivacyAccepted(app: Application) {
            if (jpushInited) {
                return
            }
            synchronized(this) {
                if (jpushInited) {
                    return
                }
                JPushInterface.init(app)
                jpushInited = true
                Log.i(TAG, "JPushInterface.init after privacy accepted")
            }
        }
    }
}
