package com.hesi.care.push;

import android.content.Context;
import android.content.Intent;

import com.hesi.care.MainActivity;
import com.jiguang.jpush.JPushEventReceiver;

import cn.jpush.android.api.NotificationMessage;

/**
 * 厂商通道通知点击时也要拉起主界面（插件默认仅 notificationType==1 时 openApp）。
 */
public class ECareJPushReceiver extends JPushEventReceiver {

    @Override
    public void onNotifyMessageOpened(Context context, NotificationMessage notificationMessage) {
        launchMainActivity(context);
        super.onNotifyMessageOpened(context, notificationMessage);
    }

    private static void launchMainActivity(Context context) {
        if (context == null) {
            return;
        }
        Intent intent = new Intent(context, MainActivity.class);
        intent.addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK
                        | Intent.FLAG_ACTIVITY_CLEAR_TOP
                        | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        context.startActivity(intent);
    }
}
