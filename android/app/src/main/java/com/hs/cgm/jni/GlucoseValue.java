package com.hs.cgm.jni;

public class GlucoseValue {
    private int id;  //记录ID号,约等于传感器激活后运行时间(分钟)
    private int ts; // 时间戳
    private int dataQuality;
    private int value;

    public GlucoseValue(int id, int ts, int dataQuality, int value) {
        this.id = id;
        this.ts = ts;
        this.dataQuality = dataQuality;
        this.value = value;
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

    public boolean valid() {
        return (getId() % 15 == 0) && (getQuality() == 0) && (getValue() > 38) &&
                (getValue() < 502);
    }
}