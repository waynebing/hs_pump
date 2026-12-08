package com.hesi.care.notification;

import android.app.Activity;
import android.content.Intent;

import androidx.annotation.NonNull;

import com.hesi.care.basechannel.BaseChannel;
import com.hesi.care.logcat.LogUtils;

import org.jetbrains.annotations.NotNull;

import io.flutter.plugin.common.BinaryMessenger;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

//应用拉起到前台
public class BringToFrontChannel extends BaseChannel {
    private static final String TAG = BringToFrontChannel.class.getSimpleName();
    private MethodChannel.Result methodResult;
    private Activity mActivity;

    private final String bringToFrontFuncName = "bringToFront";

    public BringToFrontChannel(@NotNull BinaryMessenger binaryMessenger, Activity activity) {
        super(binaryMessenger, "bring_to_front_channel");
        mActivity = activity;
    }

    @Override
    public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
        LogUtils.getInstance().log(TAG,"call.method====>" + call.method);
        switch (call.method) {
            case bringToFrontFuncName:
                methodResult = result;
                bringAppToFront();
                methodResult.success(true);
                break;
            default:
                break;
        }
    }

    private void bringAppToFront() {
        Intent intent = mActivity.getPackageManager().getLaunchIntentForPackage(mActivity.getPackageName());
        if(intent != null) {
            intent.addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK
                            | Intent.FLAG_ACTIVITY_CLEAR_TOP
                            | Intent.FLAG_ACTIVITY_SINGLE_TOP);
            mActivity.startActivity(intent);
        }
    }
}