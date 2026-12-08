package com.hs.cgm.jni;

public class cgmPostProcAlgo
{
    static {
        try {
            System.loadLibrary("postProc");
        }catch(Exception e) {
            System.out.print("Native 调用失败");
        }
    }

    // step 1:  装载算法库
    public static native boolean init();


    // step 2: 循环调用本接口，生成血糖 后处理值
    // 输入：
    //    srcData: CGM 已完成基本算法计算后的血糖值
    //
    // 输出: 完成后处理以后的血糖值
    public static native double dataProc(double srcData);

    // step 3: 卸载算法库
    public static native boolean uninit();
}
