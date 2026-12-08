package com.hesi.care.eaglenos;

import com.eaglenos.algorithm.SGFilterNative;

/**
 * Package: com.hesi.care.eaglenos
 * CreateTime: 2025/12/25
 * Description:
 */
public class CgmDataParser {
    private static final String TAG = "CgmDataParser";

    /**
     * 血糖值处理
     *
     * @param originalVals    当次读取的血糖原始值数组
     * @param preOriginalVals 当次读取的血糖原始值 前面连续6条血糖原始值
     * @param prevGluVal      当次读取的血糖值 前面1条的血糖值
     * @param k2              补偿系数
     */
    public static double[] glucoseValueFilter(double[] originalVals, double[] preOriginalVals, double prevGluVal, double k2, int preIndex, String addition) {
        double[] result = SGFilterNative.nativeFilter(originalVals, preOriginalVals, prevGluVal, k2, preIndex, addition);
        return result;
    }

}
