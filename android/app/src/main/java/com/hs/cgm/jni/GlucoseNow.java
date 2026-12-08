package com.hs.cgm.jni;

public class GlucoseNow {
    private static final String[] TREND_STRING = {
            "未确定", "快速下降", "下降", "平稳", "上升", "快速上升"
    };

    private int id;  //记录ID号,约等于传感器激活后运行时间(分钟)
    private int ts; // 时间戳
    private int dataQuality;
    private int value;
    private int trendArrow;
    private float rateOfChange;

    public GlucoseNow() {
    }

    public void setGluNow(int id, int ts, int dataQuality, int value, int trend, float rate) {
        this.id = id;
        this.ts = ts;
        this.dataQuality = dataQuality;
        this.value = value;
        this.trendArrow = trend;
        this.rateOfChange = rate;
    }

    public int getId() {
        return id;
    }

    public int getTs() {
        return ts;
    }

    public int getQuality() {
        return dataQuality;
    }

    public int getValue() {
        return value;
    }

    public String trendstr() {
        return TREND_STRING[trendArrow];
    }

    public float rate() {
        return rateOfChange;
    }

    public int trend() {
        return trendArrow;
    }
}
