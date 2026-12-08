package com.hs.librex;

public enum SensorType {
    Libre1("0"), LibreH("1"), Libre1_New("2"), Libre2("3"), Libre2Gen2("5");

    public final String value;

    SensorType(String i2) {
        this.value = i2;
    }
}
