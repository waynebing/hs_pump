package com.hesi.care.notification;

import android.app.Activity;
import android.content.Intent;

import androidx.annotation.NonNull;
import androidx.core.app.ActivityCompat;

import com.hesi.care.basechannel.BaseChannel;
import com.hesi.care.logcat.LogUtils;
import com.hesi.care.service.AliveService;

import org.jetbrains.annotations.NotNull;

import io.flutter.plugin.common.BinaryMessenger;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

public class NotificationChannel extends BaseChannel {
    private static final String TAG = NotificationChannel.class.getSimpleName();
    private MethodChannel.Result methodResult;
    private Activity mActivity;

    private final String startNotificationFuncName = "start_notification"; // 启用通知
    private final int REQUEST_POST_NOTIFICATIONS = 1001;

    public NotificationChannel(@NotNull BinaryMessenger binaryMessenger, Activity activity) {
        super(binaryMessenger, "notification_channel");
        mActivity = activity;
    }

    @Override
    public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
        methodResult = result;
        LogUtils.getInstance().log(TAG,"call.method====>" + call.method);

        switch (call.method) {
            case startNotificationFuncName:
                startNotification();
                break;
            default:
                break;
        }
    }

    private void startNotification() {
        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.TIRAMISU) {
            if (mActivity.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED) {
                ActivityCompat.requestPermissions(mActivity, new String[]{android.Manifest.permission.POST_NOTIFICATIONS}, REQUEST_POST_NOTIFICATIONS);
            } else {
                initNotification();
            }
        } else {
            initNotification();
        }
    }

    private void initNotification() {
        Intent intent = new Intent(mActivity, AliveService.class);
        mActivity.startForegroundService(intent);
    }
}
