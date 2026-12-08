package com.imedpower.gplus.customer.libre;

import java.util.List;

import androidx.annotation.NonNull;

public class AlgorithmResults
{
    public int activate;
    public List<GlucoseValue> historicGlucose;
    public int maxHistorySensortime;
    public GlucoseValue realTimeGlucose;
    public int sensorTime;
    public String serialNumber;
    public int startTime;
    public int status;
    public int trendArrow;

    @NonNull
    @Override
    public String toString() {
        return "{activate=" + activate + ", maxHistorySensortime=" + maxHistorySensortime + ", realTimeGlucose=" + realTimeGlucose
                + ", historicGlucose.size=" + (historicGlucose == null ? "0" : historicGlucose.size()) + ", sensorTime="
                + sensorTime + ", serialNumber=" + serialNumber + ", startTime=" + startTime + ", status=" + getStatusName() + "("
                + status + ")}";
    }

    public List<GlucoseValue> getHistoricGlucose() {
        return this.historicGlucose;
    }

    public GlucoseValue getRealTimeGlucose() {
        return this.realTimeGlucose;
    }

    public String getSerialNumber() {
        return this.serialNumber;
    }

    public int getStatus() {
        return this.status;
    }

    public String getStatusName() {
        int i = this.status;
        return i == 1 ? "未启动" : (i == 2) ? "启动中" : i == 3 ? "运行中" :
                i == 4 ? "已过期" : i == 5 ? "已结束" : i == 6 ? "探头异常" : i == 7 ? "读取数据异常" : i == 8 ? "不识别的nfc设备" : "未知";
    }

    public int getTrendArrow() {
        return this.trendArrow;
    }

    public boolean isLibreProStatus() {
        int i = this.status;
        return i == 1 || i == 2 || i == 3 || i == 4 || i == 5 || i == 6;
    }

    public void setHistoricGlucose(List<GlucoseValue> list) {
        this.historicGlucose = list;
    }

    public void setRealTimeGlucose(GlucoseValue glucoseValue) {
        this.realTimeGlucose = glucoseValue;
    }

    public void setSerialNumber(String str) {
        this.serialNumber = str;
    }

    public void setStatus(int i) {
        this.status = i;
    }

    public void setTrendArrow(int i) {
        this.trendArrow = i;
    }

}
