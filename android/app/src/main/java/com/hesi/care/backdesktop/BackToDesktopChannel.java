package com.hesi.care.backdesktop;

import android.app.Activity;
import androidx.annotation.NonNull;

import com.hesi.care.basechannel.BaseChannel;
import com.hesi.care.logcat.LogUtils;

import org.jetbrains.annotations.NotNull;

import io.flutter.plugin.common.BinaryMessenger;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

public class BackToDesktopChannel extends BaseChannel {
    private static final String TAG = BackToDesktopChannel.class.getSimpleName();
    private MethodChannel.Result methodResult;
    private Activity mActivity;

    private final String backToDesktopFuncName = "backToDesktop"; //回到桌面

    public BackToDesktopChannel(@NotNull BinaryMessenger binaryMessenger, Activity activity) {
        super(binaryMessenger, "back_desktop_channel");
        mActivity = activity;
    }

    @Override
    public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
        LogUtils.getInstance().log(TAG,"call.method====>" + call.method);
        switch (call.method) {
            case backToDesktopFuncName:
                methodResult = result;
                mActivity.moveTaskToBack(false);
                methodResult.success(true);
                break;
            default:
                break;
        }
    }
}
