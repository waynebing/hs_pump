package com.hesi.care.login

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.ActivityInfo
import android.graphics.Color
import android.graphics.Typeface
import android.text.TextUtils
import android.util.Log
import android.util.TypedValue
import android.view.Gravity
import android.view.Surface
import android.view.View
import android.widget.RelativeLayout
import android.widget.TextView
import android.widget.Toast
import androidx.core.graphics.toColorInt
import com.google.gson.GsonBuilder
import com.hesi.care.AgreementActivity
import com.hesi.care.basechannel.BaseChannel
import com.hesi.care.logcat.LogUtils
import com.hesi.care.utils.DensityUtils
import com.hesi.ecare.ecare_health_flutter.R
import com.mobile.auth.gatewayauth.AuthRegisterViewConfig
import com.mobile.auth.gatewayauth.AuthUIConfig
import com.mobile.auth.gatewayauth.AuthUIControlClickListener
import com.mobile.auth.gatewayauth.CustomInterface
import com.mobile.auth.gatewayauth.PhoneNumberAuthHelper
import com.mobile.auth.gatewayauth.PreLoginResultListener
import com.mobile.auth.gatewayauth.ResultCode
import com.mobile.auth.gatewayauth.TokenResultListener
import com.mobile.auth.gatewayauth.model.TokenRet
import io.flutter.plugin.common.BasicMessageChannel
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StringCodec
import org.json.JSONException
import org.json.JSONObject

class LoginChannel(binaryMessenger: BinaryMessenger, activity: Activity) : BaseChannel(binaryMessenger, "number_auth") {

    val authSecret: String =
        "CIwWTIymJk208EFz13e9MLfaUauhFzI+mmC1mJpE+VlMYt/VoaV+dRChloQ1YMTaoNZ4ZGjTwRS3vpEehTPMizBcboXAKldidlF/5H+KmL6r1B6hId5+hqR3vYxiEQLtsuCcwQaHmzWftd9ts5j9hQRbB/Cz6wvclV3C8MQHfGSJUS4aKIBelxluYkJvyk6HHG+OiiE7AQGtVuCFB9oDQz0mkwA7s0HMQ+woN4KK/qCgBX7u4dl25s2y9QmgPFixFVLZhlr2Oj2DG4P9bS8nSyKp620ytG7CUMfGe89i/28="

    //一键登录获取token
    private val methodGetToken = "get_login_token"

    //预初始化SDK，加速后续一键登录
    private val methodPreInit = "init_auth_sdk"

    //关闭登录对话框
    private var methodCloseLoginDialog = "quit_login_page"

    private val mBinaryMessenger: BinaryMessenger = binaryMessenger
    private var mActivity: Activity = activity
    private var mContext: Context = activity.application
    private var mMethodResult: MethodChannel.Result? = null

    private lateinit var mTokenListener: TokenResultListener
    private lateinit var mAuthHelper: PhoneNumberAuthHelper
    private var isSdkPreInitialized = false

    //是否正在做取号前的终端环境检测，环境检测的回调和取号回调走同一个监听器
    private var isCheckingEnv = false

    private val preInitTokenListener = object : TokenResultListener {
        override fun onTokenSuccess(s: String?) {}
        override fun onTokenFailed(s: String?) {}
    }
    var mScreenWidthDp: Int = 0
    var mScreenHeightDp: Int = 0
    lateinit var switchTV: TextView
    lateinit var layoutParams: RelativeLayout.LayoutParams

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        Log.e(TAG, "call method " + call.method);
        if (methodGetToken == call.method) {
            mMethodResult = result
            authSdkInit()
            configAuthPage()
            startLoginWithEnvCheck()
        } else if (methodPreInit == call.method) {
            preInitAuthSdk()
            result.success(true)
        } else if (methodCloseLoginDialog == call.method) {
            isCheckingEnv = false
            mAuthHelper.setAuthListener(null)
            mAuthHelper.quitLoginPage()
            this.result(hashMapOf("code" to "700000", "message" to "用户取消登录"))
            result.success(null)
        } else {
            result.notImplemented()
        }
    }

    /**
     * APP启动时预初始化阿里云号码认证SDK并加速预取号，
     * 避免用户点击登录时才初始化导致界面长时间无响应。
     */
    fun preInitAuthSdk() {
        if (isSdkPreInitialized) {
            Log.e(TAG, "auth sdk already pre-initialized")
            return
        }
        Log.e(TAG, "preInitAuthSdk")
        mAuthHelper = PhoneNumberAuthHelper.getInstance(mContext, preInitTokenListener)
        mAuthHelper.setAuthSDKInfo(authSecret)
        mAuthHelper.checkEnvAvailable()
        mAuthHelper.accelerateLoginPage(5000, object : PreLoginResultListener {
            override fun onTokenSuccess(s: String?) {
                Log.e(TAG, "accelerateLoginPage success: $s")
            }

            override fun onTokenFailed(s: String?, s1: String?) {
                Log.e(TAG, "accelerateLoginPage failed: $s, $s1")
            }
        })
        isSdkPreInitialized = true
    }

    fun authSdkInit() {
        Log.e(TAG, "call authSdkInit");
        val request = mMethodResult
        mTokenListener = object : TokenResultListener {
            override fun onTokenSuccess(var1: String) {
                if (mMethodResult !== request) return
                var tokenRet: TokenRet
                try {
                    tokenRet = TokenRet.fromJson(var1)
                    if (interceptEnvCheckResult(tokenRet.code, tokenRet.msg)) return
                    if (ResultCode.CODE_START_AUTHPAGE_SUCCESS == tokenRet.code) {
                        Log.e(TAG, "唤起授权页成功：$var1");
                        val pageMap: MutableMap<String, Any> = HashMap()
                        pageMap.put("code", tokenRet.code)
                        pageMap.put("message", "唤起授权页成功")
                        send(pageMap)
                        return
                    }

                    val map: MutableMap<String, Any> = HashMap()
                    val dataMap: MutableMap<String, Any> = HashMap()
                    if (ResultCode.CODE_SUCCESS == tokenRet.code) {
                        Log.e(TAG, "获取token成功");
                        map.put("message", "获取token成功")
                    }
                    map.put("code", tokenRet.code)
                    dataMap.put("token", tokenRet.token)
                    val gson = GsonBuilder().disableHtmlEscaping().create()
                    map.put("data", gson.toJson(dataMap).toString())
                    result(map)
                    mAuthHelper.setAuthListener(null);
                    mAuthHelper.quitLoginPage()
                } catch (ex: Exception) {
                    Log.e(TAG, "唤起授权页异常：${ex.localizedMessage}");
                }
            }

            override fun onTokenFailed(var1: String?) {
                if (mMethodResult !== request) return
                LogUtils.getInstance().log(TAG, "获取token失败：${var1}");
                var tokenRet: TokenRet
                try {
                    tokenRet = TokenRet.fromJson(var1)
                    //环境检测阶段还没有授权页，先拦住再决定是否关页面
                    if (interceptEnvCheckResult(tokenRet.code, tokenRet.msg)) return
                    mAuthHelper.quitLoginPage()
                    if(ResultCode.CODE_ERROR_USER_CANCEL == tokenRet.code
                        || ResultCode.CODE_ERROR_USER_CONTROL_CANCEL_BYBTN == tokenRet.code
                        || ResultCode.CODE_ERROR_USER_CONTROL_CANCEL_BYKEY == tokenRet.code) {
                        Log.e(TAG, "用户取消登录");
                        val cancelMap: MutableMap<String, Any> = HashMap()
                        val cancelData: MutableMap<String, Any> = HashMap()
                        cancelMap.put("code", tokenRet.code)
                        cancelMap.put("message", "用户取消登录")
                        cancelData.put("token", "")
                        val gson = GsonBuilder().disableHtmlEscaping().create()
                        cancelMap.put("data", gson.toJson(cancelData).toString())
                        result(cancelMap)
                        mAuthHelper.setAuthListener(null)
                    } else {
                        val map: MutableMap<String, Any> = HashMap()
                        val dataMap: MutableMap<String, Any> = HashMap()
                        map.put("code", "10002")
                        map.put("message", var1 + "")
                        dataMap.put("token", "")
                        val gson = GsonBuilder().disableHtmlEscaping().create()
                        map.put("data", gson.toJson(dataMap).toString())
                        result(map)
                        mAuthHelper.setAuthListener(null);
                        mAuthHelper.quitLoginPage()
                    }
                } catch (ex: Exception) {
                }
            }
        }

        mAuthHelper = PhoneNumberAuthHelper.getInstance(mContext, mTokenListener)
        mAuthHelper.setAuthSDKInfo(authSecret);
    }

    fun updateScreenSize(authPageScreenOrientation: Int) {
        var authPageScreenOrientation = authPageScreenOrientation
        val screenHeightDp: Int = DensityUtils.px2dp(mContext, DensityUtils.getPhoneHeightPixels(mContext).toFloat())
        val screenWidthDp: Int = DensityUtils.px2dp(mContext, DensityUtils.getPhoneWidthPixels(mContext).toFloat())
        var rotation: Int = mActivity.windowManager.getDefaultDisplay().rotation
        if (authPageScreenOrientation == ActivityInfo.SCREEN_ORIENTATION_BEHIND) {
            authPageScreenOrientation = mActivity.getRequestedOrientation()
        }

        if (authPageScreenOrientation == ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE || authPageScreenOrientation == ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE || authPageScreenOrientation == ActivityInfo.SCREEN_ORIENTATION_USER_LANDSCAPE) {
            rotation = Surface.ROTATION_90
        } else if (authPageScreenOrientation == ActivityInfo.SCREEN_ORIENTATION_PORTRAIT || authPageScreenOrientation == ActivityInfo.SCREEN_ORIENTATION_SENSOR_PORTRAIT || authPageScreenOrientation == ActivityInfo.SCREEN_ORIENTATION_USER_PORTRAIT) {
            rotation = Surface.ROTATION_180
        }

        when (rotation) {
            Surface.ROTATION_0, Surface.ROTATION_180 -> {
                mScreenWidthDp = screenWidthDp
                mScreenHeightDp = screenHeightDp
            }

            Surface.ROTATION_90, Surface.ROTATION_270 -> {
                mScreenWidthDp = screenHeightDp
                mScreenHeightDp = screenWidthDp
            }

            else -> {}
        }
    }

    fun initSwitchView(marginTop: Int): View {
        switchTV = TextView(mContext)
        layoutParams = RelativeLayout.LayoutParams(RelativeLayout.LayoutParams.WRAP_CONTENT, DensityUtils.dp2px(mContext, 50F))
        //一键登录按钮默认marginTop 270dp
        layoutParams.setMargins(0, DensityUtils.dp2px(mContext, marginTop.toFloat()), 0, 0)
        layoutParams.addRule(RelativeLayout.CENTER_HORIZONTAL, RelativeLayout.TRUE)
        switchTV.text = mContext.resources.getString(R.string.switch_login_method)
        switchTV.setTextColor(Color.GRAY)
        switchTV.setTextSize(TypedValue.COMPLEX_UNIT_SP, 15.0f)
        switchTV.setLayoutParams(layoutParams)
        return switchTV
    }

    fun configAuthPage() {
        mAuthHelper.setUIClickListener(object : AuthUIControlClickListener {
            override fun onClick(code: String, ctx: Context, jsonStr: String) {
                var jsonObj: JSONObject? = null
                try {
                    if (!TextUtils.isEmpty(jsonStr)) {
                        jsonObj = JSONObject(jsonStr)
                    }
                } catch (e: JSONException) {
                    jsonObj = JSONObject()
                }

                when (code) {
                    ResultCode.CODE_ERROR_USER_CANCEL -> {
                        Log.e(TAG, "点击了授权页默认返回按钮")
                        mAuthHelper.quitLoginPage()
                    }

                    ResultCode.CODE_ERROR_USER_SWITCH -> {
                        Log.e(TAG, "点击了授权页默认切换其他登录方式")
                        val map: MutableMap<String, Any> = HashMap()
                        val dataMap: MutableMap<String, Any> = HashMap()
                        map.put("code", ResultCode.CODE_ERROR_USER_SWITCH)
                        map.put("message", "切换其他登录方式")
                        dataMap.put("token", "")
                        val gson = GsonBuilder().disableHtmlEscaping().create()
                        map.put("data", gson.toJson(dataMap).toString())
                        result(map)
                    }

                    ResultCode.CODE_ERROR_USER_LOGIN_BTN -> if (!jsonObj!!.optBoolean("isChecked")) {
                        Log.e(TAG, "click login but not agree privacy rule")
//                        mAuthHelper.setProtocolChecked(true)
//                        Toast.makeText(mContext, R.string.custom_toast, Toast.LENGTH_SHORT).show()
                        val map: MutableMap<String, Any> = HashMap()
                        val dataMap: MutableMap<String, Any> = HashMap()
                        map.put("code", "900001")
                        map.put("message", "请勾选同意协议")
                        dataMap.put("token", "")
                        val gson = GsonBuilder().disableHtmlEscaping().create()
                        map.put("data", gson.toJson(dataMap).toString())
                        send(map)
                    }

                    ResultCode.CODE_ERROR_USER_CHECKBOX -> Log.e(TAG, "checkbox状态变为" + jsonObj!!.optBoolean("isChecked"))

                    ResultCode.CODE_ERROR_USER_PROTOCOL_CONTROL -> {
                        Log.e(TAG, "点击协议，" + "name: " + jsonObj!!.optString("name") + ", url: " + jsonObj.optString("url"))
                        val pIntent: Intent = Intent(mActivity, AgreementActivity::class.java)
                        pIntent.putExtra(urlKey, jsonObj.optString("url"))
                        pIntent.putExtra(titleKey, jsonObj!!.optString("name"))
                        mActivity.startActivity(pIntent)
                    }

                    ResultCode.CODE_ERROR_USER_CONTROL_CANCEL_BYBTN -> {
                        Log.e(TAG, "用户调用userControlAuthPageCancel后使用左上角返回按钮返回交由sdk接入方控制")
                        mAuthHelper.setAuthListener(null)
                        result(hashMapOf("code" to ResultCode.CODE_ERROR_USER_CONTROL_CANCEL_BYBTN, "message" to "用户取消登录"))
                        mAuthHelper.quitLoginPage()
                    }

                    ResultCode.CODE_ERROR_USER_CONTROL_CANCEL_BYKEY -> {
                        Log.e(TAG, "用户调用userControlAuthPageCancel后使用物理返回键返回交由sdk接入方控制")
                        mAuthHelper.setAuthListener(null)
                        result(hashMapOf("code" to ResultCode.CODE_ERROR_USER_CONTROL_CANCEL_BYKEY, "message" to "用户取消登录"))
                        mAuthHelper.quitLoginPage()
                    }

                    ResultCode.CODE_CLICK_AUTH_PRIVACY_WEBURL -> {
                        Log.e(TAG, "点击二次授权弹窗协议，" + "name: " + jsonObj!!.optString("name") + ", url: " + jsonObj.optString("url"))
                        val pIntent: Intent = Intent(mActivity, AgreementActivity::class.java)
                        pIntent.putExtra(urlKey, jsonObj.optString("url"))
                        pIntent.putExtra(titleKey, jsonObj!!.optString("name"))
                        mActivity.startActivity(pIntent)
                    }

                    else -> {}
                }
            }
        })

        mAuthHelper.removeAuthRegisterXmlConfig()
        mAuthHelper.removeAuthRegisterViewConfig()
        mAuthHelper.removePrivacyAuthRegisterViewConfig()
        mAuthHelper.removePrivacyRegisterXmlConfig()

        val authPageOrientation = ActivityInfo.SCREEN_ORIENTATION_SENSOR_PORTRAIT
        updateScreenSize(authPageOrientation)

//        mAuthHelper.addAuthRegisterXmlConfig(
//            AuthRegisterXmlConfig.Builder().setLayout(R.layout.custom_port_dialog_action_bar, object : AbstractPnsViewDelegate() {
//                override fun onViewCreated(view: View) {
//                    findViewById(R.id.btn_close).setOnClickListener(View.OnClickListener {
//                        fun onClick(v: View) {
//                            mAuthHelper.quitLoginPage();
//                        }
//                    });
//                }
//            }).build()
//        );

        val dialogWidth = (mScreenWidthDp * 0.8f).toInt()
        val dialogHeight = (mScreenHeightDp * 0.4f).toInt()
        //默认控件的区域 marginTop = 50dp
        val designHeight = dialogHeight - 50
        val unit = designHeight / 10
        val logBtnHeight = (unit * 1.2).toInt()
        //
        mAuthHelper.addAuthRegistViewConfig(
            "switch_msg",
            AuthRegisterViewConfig.Builder()
                    .setView(initSwitchView((unit * 5.3).toInt()))
                    .setRootViewId(AuthRegisterViewConfig.RootViewId.ROOT_VIEW_ID_BODY)
                    .setCustomInterface(object : CustomInterface {
                        override fun onClick(context: Context?) {
                            Log.e(TAG, "click 切换到短信登录方式")
                            mAuthHelper.quitLoginPage()
                            val map: MutableMap<String, Any> = HashMap()
                            val dataMap: MutableMap<String, Any> = HashMap()
                            map.put("code", ResultCode.CODE_ERROR_USER_SWITCH)
                            map.put("message", "切换其他登录方式")
                            dataMap.put("token", "")
                            val gson = GsonBuilder().disableHtmlEscaping().create()
                            map.put("data", gson.toJson(dataMap).toString())
                            result(map)
                        }
                    })
                    .build()
        )

        mAuthHelper.setAuthUIConfig(
            AuthUIConfig.Builder()
                    .setDialogHeight(dialogHeight)
                    //设置logo属性
                    .setLogoHidden(true)
                    .setLogoImgPath("mytel_app_launcher")
                    .setLogoOffsetY(0)
                    .setLogoWidth(42)
                    .setLogoHeight(42)

                    //设置手机号掩码显示控件属性
                    .setNumFieldOffsetY(0)
                    .setNumberColor(mContext.resources.getColor(R.color.privacy_text))
                    .setNumberTypeface(Typeface.defaultFromStyle(Typeface.BOLD))
                    .setNumberSizeDp(26)
                    //手机号掩码显示字体间距
//                    .setNumberTextSpace(0.3f)

                    //设置不显示
                    .setSloganHidden(true)
                    .setSloganText("为了您的账号安全，请先绑定手机号")
                    .setSloganOffsetY(unit * 3)
                    .setSloganTextSizeDp(11)

                    //设置登录按钮属性
                    .setLogBtnOffsetY(60)
                    .setLogBtnHeight(44)
                    .setLogBtnMarginLeftAndRight(30)
                    .setLogBtnTextSizeDp(20)
                    .setLogBtnText("本机号码一键登录")
                    .setLogBtnTextColor(mContext.resources.getColor(R.color.white))
                    .setLogBtnBackgroundPath("login_btn_bg")

                    //同意协议按钮样式
                    .setCheckedImgDrawable(mContext.getResources().getDrawable(R.mipmap.icon_check))
                    .setUncheckedImgDrawable(mContext.getResources().getDrawable(R.mipmap.icon_uncheck))
                    .setLightColor(true)
                    .setLogBtnToastHidden(true)
                    .setStatusBarColor(Color.TRANSPARENT)
                    .setPageBackgroundPath("dialog_page_background")
                    .setAuthPageActIn("in_activity", "out_activity")
                    .setAuthPageActOut("in_activity", "out_activity")
                    //设置认证服务协议显示属性
                    //协议文本行间距
                    .protocolLineSpaceDp(40)
                    //设置授权页运营商协议位置
                    .setPrivacyOperatorIndex(0)
                    .setVendorPrivacyPrefix("《")
                    .setVendorPrivacySuffix("》")

                    //设置App自定义协议显示属性
                    .setPrivacyBefore(mContext.resources.getString(R.string.privacy_before))
                    .setAppPrivacyOne("《隐私政策》", "file:///android_asset/privacyPolicy.html")
                    .setAppPrivacyTwo("《服务协议》", "file:///android_asset/serviceAgreement.html")
                    .setAppPrivacyColor(Color.GRAY, "#333333".toColorInt())
                    .setWebViewStatusBarColor(Color.TRANSPARENT)
                    .setNavHidden(false)
                    .setSwitchAccHidden(true)
                    .setPrivacyState(false)

                    //授权页弹窗模式点击非弹窗区域关闭授权页
                    .setTapAuthPageMaskClosePage(true)
                    .setDialogBottom(true)
                    .setScreenOrientation(authPageOrientation)
                    //二次弹窗属性
                    .setPrivacyAlertIsNeedShow(true)
                    .setPrivacyAlertIsNeedAutoLogin(true)
                    .setPrivacyAlertMaskIsNeedShow(true)
                    .setPrivacyAlertMaskAlpha(0.6F)
                    .setPrivacyAlertAlignment(Gravity.CENTER)
                    .setPrivacyAlertBackgroundColor(Color.WHITE) //二次弹窗背景
                    .setPrivacyAlertBtnBackgroundImgPath("login_btn_bg") //二次弹窗按钮背景
                    .setPrivacyAlertCloseImagPath("icon_close") //二次弹窗关闭按钮图片路径
                    .setPrivacyAlertBtnHeigth(45) //按钮高度
                    .setPrivacyAlertBtnWidth(120) //按钮宽度
                    .setPrivacyAlertBtnTextSize(17) //按钮字体大小
                    .setTapPrivacyAlertMaskCloseAlert(false) //设置二次隐私协议弹窗点击背景蒙层是否关闭弹窗。
                    .setPrivacyAlertTitleTypeface(Typeface.DEFAULT_BOLD) //二次弹窗标题字体
                    .setPrivacyAlertTitleOffsetY(25) //标题竖直方向偏移
                    .setPrivacyAlertOneColor("#333333".toColorInt()) //二次弹窗协议颜色
                    .setPrivacyAlertTwoColor("#333333".toColorInt()) //二次弹窗协议颜色
                    .setPrivacyAlertThreeColor(Color.GRAY) //二次弹窗协议中其他文字颜色
                    .setPrivacyAlertOperatorColor("#333333".toColorInt())  //二次弹窗协议颜色
                    .setPrivacyAlertWidth(dialogWidth) //二次弹窗宽度
                    .setPrivacyAlertHeight((mScreenHeightDp * 0.265f).toInt())  //二次弹窗高度
                    .setPrivacyAlertCornerRadiusArray(intArrayOf(10, 10, 10, 10))
                    .setPrivacyAlertTitleTextSize(17) //标题字体大小
                    .setPrivacyAlertTitleColor(Color.BLACK)
                    .setPrivacyAlertContentTextSize(14)
                    .setPrivacyAlertContentColor(Color.GREEN)
                    .setPrivacyAlertContentBaseColor(Color.GRAY)
                    .setPrivacyAlertBtnVerticalMargin(10) //确认按钮纵向边距
                    .setPrivacyAlertContentHorizontalMargin(20) //协议文本横向边距
                    .setPrivacyAlertContentAlignment(Gravity.CENTER)
                    .setPrivacyAlertContentVerticalMargin(15) //协议文本纵向边距
                    .setPrivacyAlertBtnTextColor(Color.WHITE)
                    .setPrivacyAlertEntryAnimation("in_activity")
                    .setPrivacyAlertExitAnimation("out_activity")
                    .create()
        )
    }

    /**
     * 取号前先做一次终端环境检测。
     * 无卡、无移动数据、无法判断运营商这三种情况本地就能得出结论，
     * 不用等 getLoginToken 内部超时，直接回给 Flutter 走验证码登录。
     */
    private fun startLoginWithEnvCheck() {
        Log.e(TAG, "startLoginWithEnvCheck")
        //启动预初始化时绑的是空实现的 preInitTokenListener，这里要重新绑回真正的监听器
        mAuthHelper = PhoneNumberAuthHelper.getInstance(mContext, mTokenListener)
        isCheckingEnv = true
        mAuthHelper.checkEnvAvailable(PhoneNumberAuthHelper.SERVICE_TYPE_LOGIN)
    }

    /**
     * 处理环境检测结果。
     * @return true 表示已经消费掉这次回调，调用方要立即 return
     */
    private fun interceptEnvCheckResult(code: String?, message: String?): Boolean {
        if (!isCheckingEnv) return false
        isCheckingEnv = false
        Log.e(TAG, "环境检测结果：code=$code, msg=$message")
        if (ResultCode.CODE_ERROR_NO_SIM_FAIL == code
                || ResultCode.CODE_ERROR_NO_MOBILE_NETWORK_FAIL == code
                || ResultCode.CODE_ERROR_OPERATOR_UNKNOWN_FAIL == code) {
            val map: MutableMap<String, Any> = HashMap()
            val dataMap: MutableMap<String, Any> = HashMap()
            map.put("code", code!!)
            map.put("message", message ?: "")
            dataMap.put("token", "")
            val gson = GsonBuilder().disableHtmlEscaping().create()
            map.put("data", gson.toJson(dataMap).toString())
            result(map)
            mAuthHelper.setAuthListener(null)
            return true
        }
        //其他结果不抢跳，交给原来的取号流程和 5 秒兜底
        login()
        return true
    }

    fun login() {
        Log.e(TAG, "call login");
        mAuthHelper = PhoneNumberAuthHelper.getInstance(mContext, mTokenListener)
        configAuthPage();
        //用户控制返回键及左上角返回按钮效果
        mAuthHelper.userControlAuthPageCancel();
        //用户禁用utdid
        //mAuthHelper.prohibitUseUtdid();
        //授权页是否跟随系统深色模式
        //mAuthHelper.setAuthPageUseDayLight(true);
        //授权页物理返回键禁用
        //mAuthHelper.closeAuthPageReturnBack(true);
        //横屏水滴屏全屏适配
        mAuthHelper.keepAuthPageLandscapeFullSreen(true);
        //sdk内置所有界面隐藏底部导航栏
        mAuthHelper.keepAllPageHideNavigationBar();
        //授权页扩大协议按钮选择范围至我已阅读并同意
        mAuthHelper.expandAuthPageCheckedScope(true);
        //弹窗式授权页在软键盘出现时自动调整位置
        //mAuthHelper.updateDialogWithKeyboard();
        mAuthHelper.getLoginToken(mContext, 5000);
    }

    fun result(msg: MutableMap<String, Any>) {
        val gson = GsonBuilder().disableHtmlEscaping().create()
        val data = gson.toJson(msg).toString()
        val pendingResult = mMethodResult
        mMethodResult = null
        pendingResult?.success(data)
    }

    fun send(msg: MutableMap<String, Any>) {
        val basicMessageChannel = BasicMessageChannel(
            mBinaryMessenger, "login_operation", StringCodec.INSTANCE)
        val gson = GsonBuilder().disableHtmlEscaping().create()
        val data = gson.toJson(msg).toString()
        basicMessageChannel.send(data)
    }

    companion object {
        @JvmField
        var urlKey: String = "urlKey"
        @JvmField
        var titleKey: String = "titleKey"
    }
}
