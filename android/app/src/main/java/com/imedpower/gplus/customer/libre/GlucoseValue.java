package com.imedpower.gplus.customer.libre;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.ArrayList;
import java.util.List;

import androidx.annotation.NonNull;

public class GlucoseValue {
    public int dataQuality;
    public int id;
    public int raw;
    //NFC读取到的值
    public int originalValue;
    //修正后的值
    public double value;
    //佩戴时间(单位:min)
    public int wearTimeMinutes;

    public String measureTime;

    public GlucoseValue(int id, int quality, int originalValue) {
        this.id = id;
        this.dataQuality = quality;
        this.originalValue = originalValue;
    }

    public int getDataQuality() {
        return this.dataQuality;
    }

    public int getId() {
        return this.id;
    }

    public int getOriginalValue() {
        return this.originalValue;
    }

    @NonNull
    @Override
    public String toString() {
        BigDecimal valueInt = BigDecimal.valueOf(originalValue)
                                        .divide(BigDecimal.valueOf(18), 1, RoundingMode.HALF_UP);
        return "{id=" + id + ", originalValue=" + originalValue + "(" + valueInt.doubleValue() +
                ")}";
    }
}
