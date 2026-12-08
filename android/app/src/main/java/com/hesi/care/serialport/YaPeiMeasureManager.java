package com.hesi.care.serialport;

import android.icu.text.SimpleDateFormat;
import android.nfc.Tag;
import android.nfc.tech.NfcV;
import android.os.Bundle;
import android.os.Handler;
import android.os.HandlerThread;
import android.os.Looper;
import android.os.Message;
import android.text.TextUtils;
import android.util.Log;

import androidx.annotation.NonNull;

import com.google.gson.Gson;
import com.hesi.care.ble.base.BluetoothManager;
import com.hesi.care.common.Constants;
import com.hesi.care.logcat.LogUtils;
import com.hesi.care.nfc.NfcChannel;
import com.hesi.care.utils.ByteUtil;
import com.hs.cgm.jni.GlucoseHistory;
import com.hs.cgm.jni.GlucoseNow;
import com.hs.cgm.jni.Natives;
import com.hs.cgm.jni.cgmPostProcAlgo;
import com.hs.librex.CalibrationInfo;
import com.hs.librex.LibreParser;
import com.hs.librex.SensorType;
import com.hs.librex.nfc.AlgNfcV;
import com.hs.librex.nfc.Gen2;
import com.imedpower.gplus.customer.libre.AlgorithmResults;
import com.imedpower.gplus.customer.libre.GlucoseValue;
import com.imedpower.gplus.customer.libre.JniLibre;

import java.io.IOException;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.ArrayList;
import java.util.Date;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Random;
import java.util.Timer;
import java.util.TimerTask;
import java.util.concurrent.atomic.AtomicBoolean;

public class YaPeiMeasureManager {
    private static final String TAG = "YaPeiMeasure";
    /** App 层错误码，对齐 cgm_dev {@code LibreOperator.ERROR_CURRENT_INVALID}(6)，非 Abbott {@link CgmState}；勿用 8（不识别的 NFC 设备） */
    private static final int APP_ERROR_CURRENT_INVALID = 9;
    private static YaPeiMeasureManager sInstance;
    public static final int NOTIFY_CGM_NFC = 1;
    public static final int ACTIVE_CGM_NFC = 2;
    public static final int READ_CGM_NFC = 3;
    public static final int READ_CGM_GLUCOSE = 4;
    public static final int SEND_MSG = 5;
    public static final int RESULT_MSG = 6;

    private static NfcChannel mNFCChannel;
    private WorkHandler mWorkHandler;
    private MainHandler mMainHandler;
    private HandlerThread mHandlerThread;

    private Tag mNfcTag;
    private NfcV mNfcV;
    private byte[] mTagId;
    private byte[] mTagInfo;
    //标志从读到界面交互整个流程是否完成
    private boolean mComplete = true;

    private String mBleName;
    private String mMac;
    private String mLibre2AuthKey;

    private SensorType mSensorType = SensorType.Libre2;

    private byte[] mCommData;
    public CalibrationInfo mCalibration;
    //CGM激活时间: 秒
    private int mActiveTimeSec;
    //CGM运行时间: 分
    private int mRunTimeMin;
    private int mCgmState;
    //CGM传感器SN
    private String mSensorSN;
    private final ArrayList<GlucoseValue> mHistoricGlucoseList = new ArrayList<>();
    private GlucoseValue mRealTimeGlu;

    //传感器状态：未知，未激活，预热中，运行中，已过期，已停止，错误
    public enum CgmState {
        UNKNOWN(0), UNACTIVATED(1), WARMINGUP(2), WORKING(3), EXPIRED(4), SHUTDOWN(5), FAILURE(6);

        private static final Map<Integer, CgmState> MAP = new HashMap<>(CgmState.values().length);

        static {
            for (CgmState state : CgmState.values()) {
                MAP.put(state.value, state);
            }
        }

        public final int value;

        CgmState(int val) {
            value = val;
        }

        public static CgmState get(int val) {
            return MAP.getOrDefault(val, UNKNOWN);
        }
    }

    private static class MainHandler extends Handler {
        @Override
        public void handleMessage(@NonNull Message msg) {
            Bundle bundle = msg.getData();
            switch (msg.what) {
                case SEND_MSG:
                    if (bundle != null) {
                        try {
                            String sendData = (String) bundle.getSerializable("sendData");
                            if (sendData != null) {
                                mNFCChannel.send(sendData);
                            }
                        } catch (ClassCastException e) {
                            LogUtils.getInstance().log(TAG, "Failed basicMessage channel ex" + e);
                        }
                    }
                    break;
                case RESULT_MSG:
                    if (bundle != null) {
                        try {
                            String resultData = (String) bundle.getSerializable("resultData");
                            if (resultData != null) {
                                mNFCChannel.result(resultData);
                            }
                        } catch (ClassCastException e) {
                            LogUtils.getInstance().log(TAG, "Failed method channel ex" + e);
                        }
                    }
                    break;
                default:
                    break;
            }
        }
    }

    private class WorkHandler extends Handler {

        public WorkHandler(@NonNull Looper looper) {
            super(looper);
        }

        @Override
        public void handleMessage(@NonNull Message msg) {
            switch (msg.what) {
                case NOTIFY_CGM_NFC:
                    readLibreInfo(true);
                    break;
                case ACTIVE_CGM_NFC:
//                    activeLibreHNfc();
                    int sensorType = msg.arg1;
                    activeLibre(sensorType);
                    break;
                case READ_CGM_NFC:
                    readLibreInfo(false);
                    break;
                case READ_CGM_GLUCOSE:
                    if (SensorType.Libre2 == mSensorType) {
                        readGluLibre2Nfc();
                    } else {
                        int offsetTime = msg.arg1;
                        int num = msg.arg2;
                        readGluLibreHNfc(offsetTime, num);
                    }
                    break;
                default:
                    break;
            }
        }
    }

    public static void init(NfcChannel nfcChannel) {
        if (sInstance == null) {
            synchronized (YaPeiMeasureManager.class) {
                if (sInstance == null) {
                    sInstance = new YaPeiMeasureManager(nfcChannel);
                }
            }
        }
    }

    public static YaPeiMeasureManager getInstance() {
        return sInstance;
    }

    public YaPeiMeasureManager(NfcChannel nfcChannel) {
        mNFCChannel = nfcChannel;
        initHandler();
    }

    private void initHandler() {
        mMainHandler = new MainHandler();
        mHandlerThread = new HandlerThread("measureManager");
        mHandlerThread.start();
        mWorkHandler = new WorkHandler(mHandlerThread.getLooper());
    }

    //此处由NFC芯片感知触发
    public void readNfc(Tag nfcTag) {
        if (mWorkHandler != null) {
            mNfcTag = nfcTag;
            mNfcV = null;
            Message msg = Message.obtain();
            msg.what = NOTIFY_CGM_NFC;
            mWorkHandler.sendMessage(msg);
        }
    }

    public void activateLibre(int sensorType) {
        if (mWorkHandler != null) {
            Message msg = Message.obtain();
            msg.what = ACTIVE_CGM_NFC;
            msg.arg1 = sensorType;
            mWorkHandler.sendMessage(msg);
        }
    }

    //此处由dart层主动调用
    public void readLibreNfc() {
        if (mWorkHandler != null) {
            Message msg = Message.obtain();
            msg.what = READ_CGM_NFC;
            mWorkHandler.sendMessage(msg);
        }
    }

    public void readLibreCgmGlu(int offsetTime, int num) {
        if (mWorkHandler != null) {
            Message msg = Message.obtain();
            msg.what = READ_CGM_GLUCOSE;
            msg.arg1 = offsetTime;
            msg.arg2 = num;
            mWorkHandler.sendMessage(msg);
        }
    }

    //获取NFC失败
    private void sendCGMError() {
        Map<String, Object> map = new HashMap<>();
        Map<String, Object> dataMap = new HashMap<>();
        map.put("status", "Success");
        map.put("message", "手机与探头接触时间太短，请保持足够接触时间。");
        dataMap.put("status", 7);
        dataMap.put("sensorTime", 0);
        dataMap.put("serialNumber", mSensorSN);
        dataMap.put("startTime", 0);
        if (SensorType.Libre2 == mSensorType) {
            dataMap.put("sensorType", 2);
        } else {
            dataMap.put("sensorType", 1);
        }
        map.put("data", new Gson().toJson(dataMap));

        String sendData = new Gson().toJson(map);
        Message msg = Message.obtain();
        msg.what = SEND_MSG;
        Bundle bundle = new Bundle();
        bundle.putSerializable("sendData", sendData);
        msg.setData(bundle);

        if (mMainHandler != null) {
            mMainHandler.sendMessage(msg);
        }
        mComplete = true;
    }

    //读取NFC失败
    private void resultCGMError() {
        Map<String, Object> map = new HashMap<>();
        Map<String, Object> dataMap = new HashMap<>();
        map.put("status", "Success");
        map.put("message", "手机与探头接触时间太短，请保持足够接触时间。");
        dataMap.put("status", 7);
        dataMap.put("sensorTime", 0);
        dataMap.put("serialNumber", mSensorSN);
        dataMap.put("startTime", 0);
        if (SensorType.Libre2 == mSensorType) {
            dataMap.put("sensorType", 2);
        } else {
            dataMap.put("sensorType", 1);
        }
        List<GlucoseValue> historyList = new ArrayList<>();
        dataMap.put("historicGlucose", historyList);
        dataMap.put("calibration", new ArrayList<>());
        GlucoseValue realTimeGlucose = new GlucoseValue(0, 0, 0);
        dataMap.put("realTimeGlucose", realTimeGlucose);
        Gson gson = new Gson();
        map.put("data", gson.toJson(dataMap).toString());

        String resultData = new Gson().toJson(map);
        Message msg = Message.obtain();
        msg.what = RESULT_MSG;
        Bundle bundle = new Bundle();
        bundle.putSerializable("resultData", resultData);
        msg.setData(bundle);

        if (mMainHandler != null) {
            mMainHandler.sendMessage(msg);
        }
        mComplete = true;
    }

    /** 对齐 cgm_dev ERROR_CURRENT_INVALID：实时 GlucoseNow.value <= 0 */
    private void resultCGMCurrentInvalid(byte[] tagData, GlucoseNow gluNow) {
        Map<String, Object> map = new HashMap<>();
        Map<String, Object> dataMap = new HashMap<>();
        map.put("status", "Success");
        map.put("message", "传感器异常，请稍后重试");
        dataMap.put("status", APP_ERROR_CURRENT_INVALID);
        putLibre2RunTimeToDataMap(dataMap, tagData, gluNow != null ? gluNow.getId() : 0);
        dataMap.put("serialNumber", mSensorSN);
        if (SensorType.Libre2 == mSensorType) {
            dataMap.put("sensorType", 2);
        } else {
            dataMap.put("sensorType", 1);
        }
        List<GlucoseValue> historyList = new ArrayList<>();
        dataMap.put("historicGlucose", historyList);
        dataMap.put("calibration", new ArrayList<>());
        GlucoseValue realTimeGlucose = new GlucoseValue(0, 0, 0);
        dataMap.put("realTimeGlucose", realTimeGlucose);
        Gson gson = new Gson();
        map.put("data", gson.toJson(dataMap).toString());

        String resultData = new Gson().toJson(map);
        Message msg = Message.obtain();
        msg.what = RESULT_MSG;
        Bundle bundle = new Bundle();
        bundle.putSerializable("resultData", resultData);
        msg.setData(bundle);

        if (mMainHandler != null) {
            mMainHandler.sendMessage(msg);
        }
        mComplete = true;
    }

    private void sendExceptionResult(String message) {
        Map<String, Object> map = new HashMap<>();
        Map<String, Object> dataMap = new HashMap<>();
        map.put("status", "Success");
        map.put("message", message);
        dataMap.put("status", 7);
        dataMap.put("sensorTime", 0);
        dataMap.put("serialNumber", "");
        dataMap.put("startTime", "");
        if (SensorType.Libre2 == mSensorType) {
            dataMap.put("sensorType", 2);
        } else {
            dataMap.put("sensorType", 1);
        }
        List<GlucoseValue> historyList = new ArrayList<>();
        dataMap.put("historicGlucose", historyList);
        dataMap.put("calibration", new ArrayList<>());
        GlucoseValue realTimeGlucose = new GlucoseValue(0, 0, 0);
        dataMap.put("realTimeGlucose", realTimeGlucose);
        Gson gson = new Gson();
        map.put("data", gson.toJson(dataMap).toString());

        String resultData = new Gson().toJson(map);
        Message msg = Message.obtain();
        msg.what = RESULT_MSG;
        Bundle bundle = new Bundle();
        bundle.putSerializable("resultData", resultData);
        msg.setData(bundle);

        if (mMainHandler != null) {
            mMainHandler.sendMessage(msg);
        }
        mComplete = true;
    }

    //Libre2 CGM 初始化中
    private void resultCGMInit(byte[] tagData, GlucoseNow gluNow) {
        Map<String, Object> map = new HashMap<>();
        Map<String, Object> dataMap = new HashMap<>();
        map.put("status", "Success");
        map.put("message", "初始化中，请等待初始化完成。");
        dataMap.put("status", 2);
        putLibre2RunTimeToDataMap(dataMap, tagData, gluNow != null ? gluNow.getId() : 0);
        dataMap.put("serialNumber", mSensorSN);
        if (SensorType.Libre2 == mSensorType) {
            dataMap.put("sensorType", 2);
        } else {
            dataMap.put("sensorType", 1);
        }
        List<GlucoseValue> historyList = new ArrayList<>();
        dataMap.put("historicGlucose", historyList);
        dataMap.put("calibration", new ArrayList<>());
        GlucoseValue realTimeGlucose = new GlucoseValue(0, 0, 0);
        dataMap.put("realTimeGlucose", realTimeGlucose);
        Gson gson = new Gson();
        map.put("data", gson.toJson(dataMap));

        String resultData = new Gson().toJson(map);
        Message msg = Message.obtain();
        msg.what = RESULT_MSG;
        Bundle bundle = new Bundle();
        bundle.putSerializable("resultData", resultData);
        msg.setData(bundle);

        if (mMainHandler != null) {
            mMainHandler.sendMessage(msg);
        }
        mComplete = true;
    }

    //Libre2 CGM 已结束
    private void resultCGMEnd() {
        Map<String, Object> map = new HashMap<>();
        Map<String, Object> dataMap = new HashMap<>();
        map.put("status", "Success");
        map.put("message", "探头已失效，请更换。");
        dataMap.put("status", CgmState.EXPIRED.value);
        dataMap.put("sensorTime", 0);
        dataMap.put("serialNumber", mSensorSN);
        dataMap.put("startTime", 0);
        if (SensorType.Libre2 == mSensorType) {
            dataMap.put("sensorType", 2);
        } else {
            dataMap.put("sensorType", 1);
        }
        List<GlucoseValue> historyList = new ArrayList<>();
        dataMap.put("historicGlucose", historyList);
        dataMap.put("calibration", new ArrayList<>());
        GlucoseValue realTimeGlucose = new GlucoseValue(0, 0, 0);
        dataMap.put("realTimeGlucose", realTimeGlucose);
        Gson gson = new Gson();
        map.put("data", gson.toJson(dataMap).toString());

        String resultData = new Gson().toJson(map);
        Message msg = Message.obtain();
        msg.what = RESULT_MSG;
        Bundle bundle = new Bundle();
        bundle.putSerializable("resultData", resultData);
        msg.setData(bundle);

        if (mMainHandler != null) {
            mMainHandler.sendMessage(msg);
        }
        mComplete = true;
    }

    public void closeNFC() {
        mComplete = true;
        try {
            LogUtils.getInstance().log(TAG, "NfcV close");
            mNfcV.close();
        } catch (Exception e2) {
            LogUtils.getInstance().log(TAG, "close ex:" + e2.getMessage());
        }
        mNFCChannel.result(new Gson().toJson(new HashMap<>()));
    }

    public Tag getNfcTag() {
        return mNfcTag;
    }

    public void setNfcTag(Tag nfcTag) {
        this.mNfcTag = nfcTag;
    }

    public boolean isComplete() {
        return mComplete;
    }

    private void readLibreInfo(boolean notify) {
        mComplete = false;
        LogUtils.getInstance().log(TAG, "read libre info start " + mNfcTag.toString());
        try {
            if (mNfcV == null) {
                mNfcV = NfcV.get(mNfcTag);
            }

            if (!mNfcV.isConnected()) {
                Log.d(TAG, "nfc connect");
                mNfcV.connect();
            }

            //读取tagId，后面解析SN号需要
            byte[] tagId = mNfcTag.getId();
            LogUtils.getInstance()
                    .log(TAG, "tagId=" + ByteUtil.bytesToHexString(tagId));
            mTagId = tagId;

            //读取patch
            byte[] patchInfo = AlgNfcV.readPatch(mNfcV);
            if (patchInfo == null) {
                resultCGMError();
                return;
            }
            LogUtils.getInstance()
                    .log(TAG, "patch info=" + ByteUtil.bytesToHexString(patchInfo));
            mTagInfo = patchInfo;
            mSensorType = LibreParser.getSensorType(patchInfo);

            //解码SN
            mSensorSN = LibreParser.decodeSn(tagId, patchInfo);
            LogUtils.getInstance().log(TAG, "sensorSN=" + mSensorSN);

            byte[] libre2TagData = null;
            if (SensorType.Libre2 == mSensorType) {
                libre2TagData = AlgNfcV.readNfcTag(mNfcV, tagId, patchInfo);
                if (libre2TagData == null) {
                    sendCGMError();
                    return;
                }
                //探头状态
                mCgmState = LibreParser.decodeCgmState(libre2TagData);
                if (mCgmState == CgmState.WARMINGUP.value || mCgmState == CgmState.WORKING.value) {
                    mCalibration = LibreParser.decodeCalibrationLibre2(libre2TagData);
                }
            } else {
                //读取通用信息
                LogUtils.getInstance()
                        .log(TAG, "read comm data start");
                mCommData = AlgNfcV.readLibreHCommData(mNfcV);
                if (mCommData == null) {
                    resultCGMError();
                    return;
                }
                LogUtils.getInstance()
                        .log(TAG, "commData=" + ByteUtil.bytesToHexString(mCommData));
                //从通用信息中获取CGM当前状态：根据cgm当前状态做做不同的逻辑处理
                mCgmState = LibreParser.decodeCgmState(mCommData);
            }
            LogUtils.getInstance()
                    .log(TAG, "sensor state = " + CgmState.get(mCgmState) + "(" + mCgmState + ")");

            if (mCgmState == CgmState.UNACTIVATED.value) {
                mRunTimeMin = 0;
                mActiveTimeSec = 0;
            } else {
                if (SensorType.Libre2 == mSensorType) {
                    applyLibre2RunTimeFromTagData(libre2TagData);
                } else {
                    mRunTimeMin = LibreParser.decodeSensorRunTime(mCommData);
                    mActiveTimeSec = LibreParser.decodeActiveTime(mCommData);
                }
            }
            LogUtils.getInstance()
                    .log(TAG, "activeTime=" + mActiveTimeSec + ", mRunTimeMin = " + mRunTimeMin);
            Map<String, Object> map = new HashMap<>();
            Map<String, Object> dataMap = new HashMap<>();
            map.put("status", "Success");
            map.put("message", "获取信息成功");
            dataMap.put("status", mCgmState);
            dataMap.put("sensorTime", mRunTimeMin);
            dataMap.put("serialNumber", mSensorSN);
            dataMap.put("startTime", mActiveTimeSec);
            if (SensorType.Libre2 == mSensorType) {
                dataMap.put("sensorType", 2);
            } else {
                dataMap.put("sensorType", 1);
            }
            map.put("data", new Gson().toJson(dataMap));

            String resultData = new Gson().toJson(map);
            Message msg = Message.obtain();
            Bundle bundle = new Bundle();
            if (notify) {
                msg.what = SEND_MSG;
                bundle.putSerializable("sendData", resultData);
            } else {
                msg.what = RESULT_MSG;
                bundle.putSerializable("resultData", resultData);
            }
            msg.setData(bundle);
            if (mMainHandler != null) {
                mMainHandler.sendMessage(msg);
            }

            mComplete = true;
        } catch (Exception e1) {
            sendExceptionResult(e1.toString());
            mComplete = true;
            LogUtils.getInstance().log(TAG, "read libre info ex:" + e1.getMessage());
            try {
                LogUtils.getInstance().log(TAG, "NfcV close");
                mNfcV.close();
            } catch (Exception e2) {
                LogUtils.getInstance().log(TAG, "close ex:" + e2.getMessage());
            }
        }
        LogUtils.getInstance().log(TAG, "read end");
    }

    //so库激活CGM
    private void activeLibreHSo() {
        AlgorithmResults activateResult = JniLibre.activateLibrePro(mNfcV, mNfcTag);
        LogUtils.getInstance().log(TAG, "activate result" + activateResult);
        Map<String, Object> map = new HashMap<>();
        Map<String, Object> dataMap = new HashMap<>();
        map.put("status", "Success");
        map.put("message", "获取信息成功");
        dataMap.put("activeResult", activateResult.status);
        map.put("data", new Gson().toJson(dataMap));

        String resultData = new Gson().toJson(map);
        Message msg = Message.obtain();
        msg.what = RESULT_MSG;
        Bundle bundle = new Bundle();
        bundle.putSerializable("resultData", resultData);
        msg.setData(bundle);

        if (mMainHandler != null) {
            mMainHandler.sendMessage(msg);
        }

        mComplete = true;
    }

    //NFC命令码激活CGM
    private void activeLibreHNfc() {
        //未启动状态时，执行激活
        byte[] activeResult = AlgNfcV.activeLibreH(mNfcV);

        int activateResult;
        if (activeResult == null) {
            LogUtils.getInstance().log(TAG, "active fail");
            activateResult = -1;
        } else {
            String activeResultHex = ByteUtil.bytesToHexString(activeResult);
            LogUtils.getInstance().log(TAG, "active result=" + activeResultHex);
            try {
                activateResult = Integer.parseInt(activeResultHex, 16);
            } catch (NumberFormatException ex) {
                LogUtils.getInstance().log(TAG, "parse active result fail, ex=" + ex.getMessage());
                activateResult = -1;
            }
        }

        LogUtils.getInstance().log(TAG, "activate result" + activateResult);
        Map<String, Object> map = new HashMap<>();
        Map<String, Object> dataMap = new HashMap<>();
        map.put("status", "Success");
        map.put("message", "获取信息成功");
        dataMap.put("activeResult", activateResult);
        map.put("data", new Gson().toJson(dataMap));

        String resultData = new Gson().toJson(map);
        Message msg = Message.obtain();
        msg.what = RESULT_MSG;
        Bundle bundle = new Bundle();
        bundle.putSerializable("resultData", resultData);
        msg.setData(bundle);

        if (mMainHandler != null) {
            mMainHandler.sendMessage(msg);
        }

        mComplete = true;
    }

    private void activeLibre2Nfc(byte[] tagInfo, byte[] tagUid) {
        boolean result = AlgNfcV.activate(mNfcTag, tagInfo, tagUid);
        //todo 上报激活结果，由上层根据结果继续下一步
    }

    private void activeLibre(int sensorType) {
        int activateResult;
        if(sensorType == Constants.SENSOR_TYPE_LIBRE2) {
            boolean success = AlgNfcV.activate(mNfcTag, mTagInfo, mTagId);
            if (success) {
                activateResult = 1;
            } else {
                activateResult = -1;
            }
        } else {
            //未启动状态时，执行激活
            byte[] activeResult = AlgNfcV.activeLibreH(mNfcV);
            if (activeResult == null) {
                LogUtils.getInstance().log(TAG, "active fail");
                activateResult = -1;
            } else {
                String activeResultHex = ByteUtil.bytesToHexString(activeResult);
                LogUtils.getInstance().log(TAG, "active result=" + activeResultHex);
                try {
                    activateResult = Integer.parseInt(activeResultHex, 16);
                } catch (NumberFormatException ex) {
                    LogUtils.getInstance()
                            .log(TAG, "parse active result fail, ex=" + ex.getMessage());
                    activateResult = -1;
                }
            }
        }

        LogUtils.getInstance().log(TAG, "activate result" + activateResult);
        Map<String, Object> map = new HashMap<>();
        Map<String, Object> dataMap = new HashMap<>();
        map.put("status", "Success");
        map.put("message", "获取信息成功");
        if (SensorType.Libre2 == mSensorType) {
            dataMap.put("sensorType", 2);
        } else {
            dataMap.put("sensorType", 1);
        }
        dataMap.put("activeResult", activateResult);
        map.put("data", new Gson().toJson(dataMap));

        String resultData = new Gson().toJson(map);
        Message msg = Message.obtain();
        msg.what = RESULT_MSG;
        Bundle bundle = new Bundle();
        bundle.putSerializable("resultData", resultData);
        msg.setData(bundle);

        if (mMainHandler != null) {
            mMainHandler.sendMessage(msg);
        }

        mComplete = true;

    }

    //so库读取血糖数据
    private void readGluLibreHSo(int offsetTime, int num) {
        mComplete = false;
        LogUtils.getInstance().log(TAG, "read libre glucose(nfc), offsetTime=" + offsetTime);
        try {
            AlgorithmResults result = JniLibre.readLibreProGlucose(mNfcV, mNfcTag, offsetTime, num);
            LogUtils.getInstance().log(TAG, "read glucose result" + result);
            Gson gson = new Gson();
            Map<String, Object> map = new HashMap<>();
            Map<String, Object> dataMap = new HashMap<>();
            map.put("status", "Success");
            map.put("message", "获取信息成功");
            dataMap.put("status", result.status);
            dataMap.put("sensorTime", result.sensorTime);
            dataMap.put("serialNumber", result.serialNumber);
            dataMap.put("startTime", result.startTime);
            List<GlucoseValue> historyList = new ArrayList<>();
            if (result.historicGlucose != null) {
                for (GlucoseValue glucoseValue : result.historicGlucose) {
                    historyList.add(glucoseValue);
                }
            }
            dataMap.put("historicGlucose", historyList);
            dataMap.put("calibration", mCalibration);
            if (result.realTimeGlucose != null) {
                GlucoseValue realTimeGlucose = new GlucoseValue(result.realTimeGlucose.getId(), 0,
                                                                result.realTimeGlucose.getOriginalValue());
                dataMap.put("realTimeGlucose", realTimeGlucose);
            }
            map.put("data", gson.toJson(dataMap));

            String resultData = new Gson().toJson(map);
            Message msg = Message.obtain();
            msg.what = RESULT_MSG;
            Bundle bundle = new Bundle();
            bundle.putSerializable("resultData", resultData);
            msg.setData(bundle);

            if (mMainHandler != null) {
                mMainHandler.sendMessage(msg);
            }

            mComplete = true;
        } catch (Exception e1) {
            sendExceptionResult(e1.toString());
            mComplete = true;
            LogUtils.getInstance().log(TAG, "read glucose ex:" + e1.getMessage());
            try {
                LogUtils.getInstance().log(TAG, "NfcV close");
                mNfcV.close();
            } catch (Exception e2) {
                LogUtils.getInstance().log(TAG, "close ex:" + e2.getMessage());
            }
        }
    }

    //读取激活后的所有历史记录
    private void readAllRecord(NfcV nfcV, int recordNum) {
        mHistoricGlucoseList.clear();
        mRealTimeGlu = null;
        //每条记录占6个字节，需要读取的总字节数 = recordNum * 6
        //NFC存储每个块是8个字节，需要读取的块数= recordNum*6 / 8，但需考虑不是恰好可以被8整除，所以总字节数需要加5
        int blkNum = (recordNum * 6 + 7) / 8;
        LogUtils.getInstance().log(TAG, "read all record start(blkNum=" + blkNum + ")");
        byte[] recordBytes = AlgNfcV.readBlockData(nfcV, 22, blkNum);
//        Log.e(TAG, "all rawBytes=" + ByteUtil.bytesToHexString(recordBytes));
        if (recordBytes == null) {
            resultCGMError();
            return;
        }

        int rcdArrLength = recordBytes.length / 6;
        LogUtils.getInstance()
                .log(TAG, "records bytes length=" + recordBytes.length + ", num=" + rcdArrLength);
        byte[][] recordArr = new byte[rcdArrLength][6];
        for (int i = 0; i < rcdArrLength; i++) {
            System.arraycopy(recordBytes, i * 6, recordArr[i], 0, 6);
            GlucoseValue gluVal =
                    LibreParser.decodeGluLibreH(recordArr[i], (i + 1) * 15, mCalibration);
            if (gluVal != null) {
                mHistoricGlucoseList.add(gluVal);
            }
        }
    }

    /**
     * 读取指定时间范围的历史记录
     *
     * @param startTime 准备读取的历史记录中第一条的时间偏移（相对于激活时间，单位：分钟），比如第5条的时间偏移是75分钟，第6条的是90分钟
     * @param endTime   读取记录的截止时间点（单位：分钟）
     */
    private void readRecord(NfcV nfcV, int startTime, int endTime) {
        mHistoricGlucoseList.clear();
        mRealTimeGlu = null;
        //血糖记录是每15分钟一条，所以此处需要将开始记录时间处理
        if (startTime % 15 != 0) {
            startTime = startTime + (15 - (startTime % 15));
        }
        //计算起始记录的序号
        int startRcdIndex = startTime / 15 - 1;
        //计算首条记录在NFC存储中所占的数据块位置序号
        int startBlkIndex = startRcdIndex * 6 / 8;
        //计算起始数据记录字节偏移
        int startRcdOffset = (startRcdIndex * 6) % 8;
        //计算结束记录的序号
        int endRcdIndex = endTime / 15 - 1;
        //计算结束记录在NFC存储中所占的数据库位置序号
        int endBlkIndex = (endRcdIndex * 6 + 7) / 8;
        //计算需要读取的数据块数量
        int readBlkNum = endBlkIndex - startBlkIndex;
        //读取记录
        LogUtils.getInstance()
                .log(TAG, "read timeRange=" + startTime + " ~ " + endTime + ", blkRange=" +
                        (startBlkIndex + 22) + " ~ " + endBlkIndex + ", blkNum=" + readBlkNum);
        byte[] recordBytes = AlgNfcV.readBlockData(nfcV, startBlkIndex + 22, readBlkNum);
        if (recordBytes == null) {
            resultCGMError();
            return;
        }

        //读取的记录所占的总字节数
        int readByteLength = (endRcdIndex - startRcdIndex) * 6;
        byte[] records = new byte[readByteLength];
        //根据偏移位置取有效的数据
        System.arraycopy(recordBytes, startRcdOffset, records, 0, readByteLength);

        int rcdArrLength = records.length / 6;
        LogUtils.getInstance()
                .log(TAG, "records bytes.length=" + records.length + ", num=" + rcdArrLength);
        byte[][] recordArr = new byte[rcdArrLength][6];
        int id = 0;
        for (int i = 0; i < rcdArrLength; i++) {
            System.arraycopy(records, i * 6, recordArr[i], 0, 6);
            id = startTime + i * 15;
            GlucoseValue gluVal = LibreParser.decodeGluLibreH(recordArr[i], id, mCalibration);
            if (gluVal != null) {
                mHistoricGlucoseList.add(gluVal);
            }
        }
    }

    private List<GlucoseValue> getValidData(List<GlucoseValue> values) {
        if (values == null || values.isEmpty()) {
            return values;
        }

        int end = values.size() - 1;
        for (int i = values.size() - 1; i >= 0; i--) {
            if (values.get(i).originalValue == 0) {
                if (i == 0) {
                    end = -1;
                    break;
                }
                continue;
            }
            end = i;
            break;
        }
        LogUtils.getInstance().log(TAG, "end=" + end);

        if (end == -1) {
            return null;
        }
        return values.subList(0, end + 1);
    }

    private int getPrevNotZero(List<GlucoseValue> values, int start) {
        for (int i = start - 1; i > 0; i--) {
            if (values.get(i) != null && values.get(i).originalValue != 0) {
                return values.get(i).originalValue;
            }
        }
        return 0;
    }

    private int getNextNotZero(List<GlucoseValue> values, int start) {
        for (int i = start + 1; i < values.size(); i++) {
            if (values.get(i) != null && values.get(i).originalValue != 0) {
                return values.get(i).originalValue;
            }
        }
        return 0;
    }

    /**
     * 取[min-max]闭区间的随机数，包含边界值min和max
     *
     * @return 随机数
     */
    public static int randomIntValue(int val1, int val2) {
        if (val1 == val2) {
            return val1;
        }
        Random random = new Random();
        int min = Math.min(val1, val2);
        int max = Math.max(val1, val2);
        return random.nextInt(max - min) + min;
    }

    //对解析后的血糖数据进行修正
    private void processCgmDataNfc() {
        List<GlucoseValue> values = getValidData(mHistoricGlucoseList);
        if (values != null && !values.isEmpty()) {
            LogUtils.getInstance().log(TAG, "glucose num=" + values.size());
            GlucoseValue glu;
            BigDecimal valueInt;
            //装载算法库
            cgmPostProcAlgo.init();
            for (int i = 0; i < values.size(); i++) {
                glu = values.get(i);
                //对于测量值为0的特殊处理
                if (glu.originalValue == 0) {
                    //如果不是当次读取的最后一条，则根据前后一条的值产生一个随机数作为当前值，否则直接取
                    int prevNotZero = getPrevNotZero(values, i);
                    int nextNotZero = getNextNotZero(values, i);
                    glu.originalValue = randomIntValue(prevNotZero, nextNotZero);
                }
                valueInt = BigDecimal.valueOf(glu.originalValue)
                                     .divide(BigDecimal.valueOf(18), 1, RoundingMode.HALF_UP);
                //处理血糖值
                values.get(i).value = cgmPostProcAlgo.dataProc(valueInt.doubleValue());
            }
            //卸载算法库
            cgmPostProcAlgo.uninit();

            //运行中，实时值加入列表中
            if (mCgmState == CgmState.WORKING.value && mRunTimeMin > 60) {
                //解析最后一条实时记录的索引号
                int realGluIndex = ByteUtil.unsignedBytesToInt(mCommData[76], mCommData[77]);
                Log.e(TAG, "realTimeGlu index=" + realGluIndex);
                //解析实时血糖记录
                mRealTimeGlu =
                        LibreParser.decodeRealtimeGluLibreH(mCommData, mRunTimeMin, realGluIndex,
                                                            mCalibration);
            }
        }
        LogUtils.getInstance()
                .log(TAG, "read glucose(nfc) end, num=" + mHistoricGlucoseList.size());
    }

    //NFC命令读取血糖数据
    private void readGluLibreHNfc(int offsetTime, int num) {
        mComplete = false;
        LogUtils.getInstance().log(TAG, "read libre glucose(nfc), offsetTime=" + offsetTime);
        try {
            //解析记录总条数
            int rcdNum = LibreParser.decodeRecordTotalNum(mCommData);
            LogUtils.getInstance()
                    .log(TAG, "runTime=" + mRunTimeMin + "(min), records num=" + rcdNum);
            //计算校准数据
            mCalibration = LibreParser.decodeCalibrationLibreH(mCommData);
            Log.d(TAG, "calibration " + mCalibration);

            //已激活（运行中）或 已经停止工作（即配戴满14天），可以读取血糖记录
            if (offsetTime == 60) {
                //读取的起始时间点是60分钟，那就是读取当前所有记录
                readAllRecord(mNfcV, rcdNum);
            } else {
                //读取从起始时间到当前运行时间的所有记录
                readRecord(mNfcV, offsetTime, rcdNum * 15);
            }

            //解析CGM数据
            processCgmDataNfc();

            Gson gson = new Gson();
            Map<String, Object> map = new HashMap<>();
            Map<String, Object> dataMap = new HashMap<>();
            map.put("status", "Success");
            map.put("message", "获取信息成功");
            dataMap.put("status", mCgmState);
            dataMap.put("sensorTime", mRunTimeMin);
            dataMap.put("serialNumber", mSensorSN);
            dataMap.put("startTime", mActiveTimeSec);
            if (SensorType.Libre2 == mSensorType) {
                dataMap.put("sensorType", 2);
            } else {
                dataMap.put("sensorType", 1);
            }
            List<GlucoseValue> historyList = new ArrayList<>(mHistoricGlucoseList);
            dataMap.put("historicGlucose", historyList);
            dataMap.put("calibration", mCalibration);
            if (mRealTimeGlu != null) {
                dataMap.put("realTimeGlucose", mRealTimeGlu);
            }
            map.put("data", gson.toJson(dataMap));

            String resultData = new Gson().toJson(map);
            Message msg = Message.obtain();
            msg.what = RESULT_MSG;
            Bundle bundle = new Bundle();
            bundle.putSerializable("resultData", resultData);
            msg.setData(bundle);

            if (mMainHandler != null) {
                mMainHandler.sendMessage(msg);
            }

            mComplete = true;
        } catch (Exception e1) {
            sendExceptionResult(e1.toString());
            mComplete = true;
            LogUtils.getInstance().log(TAG, "read glucose ex:" + e1.getMessage());
            try {
                LogUtils.getInstance().log(TAG, "NfcV close");
                mNfcV.close();
            } catch (Exception e2) {
                LogUtils.getInstance().log(TAG, "close ex:" + e2.getMessage());
            }
        }
    }

    private void readGluLibre2Nfc() {
        mHistoricGlucoseList.clear();
        mRealTimeGlu = null;
        mComplete = false;
        if (!mNfcV.isConnected()) {
            try {
                mNfcV.connect();
            } catch (IOException e) {
                Log.e(TAG, "read cgm glucose error:" + e.getMessage());
                //todo 失败处理，需要上报到UI层
                sendExceptionResult(e.toString());
                return;
            }
        }

        if (mTagId == null) {
            mTagId = mNfcTag.getId();
        }

        if (mTagInfo == null) {
            mTagInfo = AlgNfcV.readPatch(mNfcV);
        }

        if (mTagInfo == null) {
            Log.e(TAG, "read patch fail");
            resultCGMError();
            return;
        }

        byte[] tagData = AlgNfcV.readNfcTag(mNfcV, mTagId, mTagInfo);
        if (tagData == null) {
            resultCGMError();
            return;
        }

        mCalibration = LibreParser.decodeCalibrationLibre2(tagData);
        Log.d(TAG, "calibration " + mCalibration);
        mCgmState = LibreParser.decodeCgmState(tagData);

        GlucoseHistory gluHistory = new GlucoseHistory();
        GlucoseNow gluNow = new GlucoseNow();
        //算法库解析
        int uit = Natives.nfcdata(mTagId, mTagInfo, tagData, gluHistory, gluNow);
        if(gluNow.getId() <= 60) {
            Log.d(TAG, "current glucose value id <= 60");
            resultCGMInit(tagData, gluNow);
            return;
        }

        if(gluNow.getId() > 20160) {
            Log.d(TAG, "current glucose value id = " + gluNow.getId());
            resultCGMEnd();
            return;
        }

        if(gluNow.getValue() <= 0) {
            Log.d(TAG, "current glucose value <= 0");
            resultCGMCurrentInvalid(tagData, gluNow);
            return;
        }

        if (uit == 0) {
            LogUtils.getInstance().log(TAG, "NFC 最近8小时血糖值：");
            cgmPostProcAlgo.init();
            //最近8小时记录，共31条 间隔15分钟一条记录
            for (int i = 0; i < gluHistory.size(); i++) {
                Date date = new Date((gluNow.getTs() - gluNow.getId()*60L + gluHistory.get(i).getId()*60L) * 1000L);
                SimpleDateFormat format = new SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.CHINESE);
                String strTime = format.format(date);

                GlucoseValue glucoseValue =
                        new GlucoseValue(gluHistory.get(i).getId(), gluHistory.get(i).getQuality(),
                                         gluHistory.get(i).getValue());
                BigDecimal value = BigDecimal.valueOf(glucoseValue.originalValue).divide(BigDecimal.valueOf(18), 1, RoundingMode.HALF_UP);
//                glucoseValue.value = value.doubleValue();
                glucoseValue.value = cgmPostProcAlgo.dataProc(value.doubleValue());
                glucoseValue.measureTime = strTime;
                LogUtils.getInstance().log(TAG, glucoseValue.toString() +", measureTime= "+strTime);
                mHistoricGlucoseList.add(glucoseValue);
            }
            cgmPostProcAlgo.uninit();

            //当前最新记录(最近1分钟值)
            GlucoseValue realTimeGlu =
                    new GlucoseValue(gluNow.getId(), gluNow.getQuality(), gluNow.getValue());
            BigDecimal value = BigDecimal.valueOf(realTimeGlu.originalValue).divide(BigDecimal.valueOf(18), 1, RoundingMode.HALF_UP);
            realTimeGlu.value = value.doubleValue();
            LogUtils.getInstance().log(TAG, "NFC 当前血糖值 " + realTimeGlu);
            mRealTimeGlu = realTimeGlu;
            mRunTimeMin = realTimeGlu.id;
            mActiveTimeSec = gluNow.getTs() - mRunTimeMin*60;
            Gson gson = new Gson();
            Map<String, Object> map = new HashMap<>();
            Map<String, Object> dataMap = new HashMap<>();
            map.put("status", "Success");
            map.put("message", "获取信息成功");
            dataMap.put("status", mCgmState);
            dataMap.put("sensorTime", mRunTimeMin);
            dataMap.put("serialNumber", mSensorSN);
            dataMap.put("startTime", mActiveTimeSec);
            if (SensorType.Libre2 == mSensorType) {
                dataMap.put("sensorType", 2);
            } else {
                dataMap.put("sensorType", 1);
            }
            List<GlucoseValue> historyList = new ArrayList<>(mHistoricGlucoseList);
            dataMap.put("historicGlucose", historyList);
            dataMap.put("calibration", mCalibration);
            dataMap.put("realTimeGlucose", mRealTimeGlu);
            map.put("data", gson.toJson(dataMap));

            String resultData = new Gson().toJson(map);
            Message msg = Message.obtain();
            msg.what = RESULT_MSG;
            Bundle bundle = new Bundle();
            bundle.putSerializable("resultData", resultData);
            msg.setData(bundle);

            if (mMainHandler != null) {
                mMainHandler.sendMessage(msg);
            }
            mComplete = true;
        } else {
            LogUtils.getInstance().log(TAG, "uit ===== " +uit);
            resultCGMError();
        }
    }

    /** 对齐 cgm_dev：GlucoseNow.id 优先，否则 tagData[316-317] */
    private int resolveLibre2RunTimeMin(byte[] tagData, int gluNowId) {
        if (gluNowId > 0) {
            return gluNowId;
        }
        if (tagData != null) {
            return LibreParser.decodeRunTimeLibre2(tagData);
        }
        return 0;
    }

    private int startTimeSecFromRunTimeMin(int runTimeMin) {
        if (runTimeMin <= 0) {
            return 0;
        }
        return (int) (System.currentTimeMillis() / 1000 - runTimeMin * 60L);
    }

    private void putLibre2RunTimeToDataMap(Map<String, Object> dataMap, byte[] tagData, int gluNowId) {
        int runTimeMin = resolveLibre2RunTimeMin(tagData, gluNowId);
        dataMap.put("sensorTime", runTimeMin);
        dataMap.put("startTime", startTimeSecFromRunTimeMin(runTimeMin));
    }

    private void applyLibre2RunTimeFromTagData(byte[] tagData) {
        mRunTimeMin = LibreParser.decodeRunTimeLibre2(tagData);
        mActiveTimeSec = startTimeSecFromRunTimeMin(mRunTimeMin);
    }

    //开启libre2蓝牙流
    public void enableLibre2BleStream() {
        Log.d(TAG, "goto enable ble stream");
        Map<String, Object> map = new HashMap<>();
        Map<String, Object> dataMap = new HashMap<>();
        if (!mNfcV.isConnected()) {
            try {
                mNfcV.connect();
            } catch (IOException e) {
                LogUtils.getInstance().log(TAG, "enable ble stream error:" + e.getMessage());
                map.put("status", "Failed");
                map.put("message", e.getMessage());
                String resultData = new Gson().toJson(map);
                Message msg = Message.obtain();
                msg.what = RESULT_MSG;
                Bundle bundle = new Bundle();
                bundle.putSerializable("resultData", resultData);
                msg.setData(bundle);
                if (mMainHandler != null) {
                    mMainHandler.sendMessage(msg);
                }
                mComplete = true;
                return;
            }
        }

        if (mTagId == null) {
            mTagId = mNfcTag.getId();
        }

        byte[] longKey = new byte[12];
        byte[] bleMac = new byte[6];

        boolean enableResult = Gen2.gen2enableStreaming(mNfcV, mTagId, longKey, bleMac);
        Log.d(TAG, "enableResult=" + enableResult);
        if (enableResult) {
            mMac = ByteUtil.bytesToMacAddress(bleMac);
            mLibre2AuthKey = ByteUtil.bytesToHexString(longKey);
            String tagIdHex = ByteUtil.bytesToHexString(mTagId);
            mBleName = "ABBOTT" + mSensorSN;
            Log.e(TAG, "name = " + mBleName + ", mac = " + mMac + ", auth = " + mLibre2AuthKey);

            map.put("status", "Success");
            map.put("message", "获取longkey成功");
            dataMap.put("bluetoothName", mBleName);
            dataMap.put("macAddress", mMac);
            dataMap.put("authKey", mLibre2AuthKey);
            dataMap.put("tagId", tagIdHex);
            Gson gson = new Gson();
            map.put("data", gson.toJson(dataMap));

            String resultData = new Gson().toJson(map);
            Message msg = Message.obtain();
            msg.what = RESULT_MSG;
            Bundle bundle = new Bundle();
            bundle.putSerializable("resultData", resultData);
            msg.setData(bundle);

            if (mMainHandler != null) {
                mMainHandler.sendMessage(msg);
            }

//            if (!"00:00:00:00:00:00".equals(mMac)) {
//                bleTest();
//            }
        } else {
            map.put("status", "Failed");
            map.put("message", "获取longkey失败");
            String resultData = new Gson().toJson(map);

            Message msg = Message.obtain();
            msg.what = RESULT_MSG;
            Bundle bundle = new Bundle();
            bundle.putSerializable("resultData", resultData);
            msg.setData(bundle);
            if (mMainHandler != null) {
                mMainHandler.sendMessage(msg);
            }
        }
        mComplete = true;
    }

    private final AtomicBoolean mConnecting = new AtomicBoolean(false);
    private final AtomicBoolean mConnected = new AtomicBoolean(false);

    public byte[] getTagId() {
        return mTagId;
    }

    public String getLibre2Auth() {
        return mLibre2AuthKey;
    }

    private void connectDevice() {
        if (TextUtils.isEmpty(mMac)) {
            Log.e(TAG, "mac is empty");
            return;
        }
        Log.d(TAG, "auto connect start " + mMac);
        mConnecting.set(true);
        BluetoothManager.getInstance().connectBle(mBleName, mMac);
    }

    public void setConnected(boolean val) {
        mConnected.set(val);
        mConnecting.set(false);
    }

    private void bleTest() {
        Timer timer = new Timer();
        timer.schedule(new TimerTask() {
            @Override
            public void run() {
                if (!mConnecting.get() && !mConnected.get()) {
                    //重新安排下一次执行;
                    connectDevice();
                }
            }
        }, 3000, 5000);
    }
}
