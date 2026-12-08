package com.hs.cgm.jni;

import java.util.ArrayList;
import java.util.List;

public class GlucoseHistory {
    private final List<GlucoseValue> list = new ArrayList<>();

    // JAVA 端调用
    public GlucoseValue get(int index) {
        return list.get(index);
    }

    // C++ 调用
    public void add(GlucoseValue value) {
        list.add(value);
    }

    // JAVA 端调用
    public int size() {
        return list.size();
    }
}