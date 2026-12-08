package com.hesi.care.logcat;
import android.os.Bundle;
import android.os.Handler;
import android.os.HandlerThread;
import android.os.Message;

import androidx.annotation.NonNull;

import com.google.gson.Gson;
import com.hesi.care.serialport.YaPeiMeasureManager;

import java.util.HashMap;
import java.util.Map;

import io.flutter.plugin.common.BasicMessageChannel;
import io.flutter.plugin.common.BinaryMessenger;
import io.flutter.plugin.common.StringCodec;

public class LogUtils
{
    private static BasicMessageChannel<String> basicMessageChannel;
    private static LogUtils sInstance;
    public static final int SEND_MSG = 1;
    private MainHandler mMainHandler;

    private static class MainHandler extends Handler {
        @Override
        public void handleMessage(@NonNull Message msg) {
            Bundle bundle = msg.getData();
            switch (msg.what) {
                case SEND_MSG:
                    if (bundle != null) {
                        String sendData = (String)bundle.getSerializable("sendData");
                        basicMessageChannel.send(sendData);
                    }
                    break;
                default:
                    break;
            }
        }
    }

    public static void init(BinaryMessenger binaryMessenger) {
        if (sInstance == null) {
            synchronized (LogUtils.class) {
                if (sInstance == null) {
                    sInstance = new LogUtils(binaryMessenger);
                }
            }
        }
    }

    public static LogUtils getInstance() {
        return sInstance;
    }

    private LogUtils(BinaryMessenger binaryMessenger) {
        basicMessageChannel = new BasicMessageChannel<>(binaryMessenger, "log_info_channel",
                                                        StringCodec.INSTANCE);
        initHandler();
    }

    public void log(String tag,String message)
    {
        Map<String,String> map = new HashMap<>();
        map.put("tag",tag);
        map.put("message",message);
        String data = new Gson().toJson(map);

        Message msg = Message.obtain();
        msg.what = SEND_MSG;
        Bundle bundle = new Bundle();
        bundle.putSerializable("sendData", data);
        msg.setData(bundle);
        mMainHandler.sendMessage(msg);
    }

    private void initHandler() {
        mMainHandler = new MainHandler();
    }
}
