package com.imedpower.gplus.customer.libre;

import android.nfc.Tag;
import android.nfc.tech.NfcV;
import android.util.Log;

public class JniLibre
{

    static {
        System.loadLibrary("jniLibre");
    }

    //启动CGM传感器
    public static native AlgorithmResults activateLibrePro(NfcV nfcV, Tag tag);

    //读取CGM传感器信息
    public static native AlgorithmResults readLibreProInfo(NfcV nfcV, Tag tag);

    /**
     * 从CGM传感器读取有效血糖数据
     *
     * @param nfcV      数据格式，通过tag获取
     * @param tag       nfc标签，从系统广播信息获取
     * @param startTime 指定从哪一条（包含）血糖数据开始获取，值是血糖数据距离CGM传感器启动时间的时间间距，因为是每15分钟产生一条数据，所以是15的整数倍，
     *                  比如第1条血糖数据对应是60分钟，第2条血糖数据对应是75分钟，依次类推。
     * @param number    指定获取数据条数，传入0则表示获取startTime后的所有数据
     */
    public static native AlgorithmResults readLibreProGlucose(NfcV nfcV, Tag tag, int startTime, int number);
}
