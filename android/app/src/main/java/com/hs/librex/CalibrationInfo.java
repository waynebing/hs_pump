package com.hs.librex;

import androidx.annotation.NonNull;

public class CalibrationInfo {
    public int i1;
    public int i2;
    public int i3;
    public int i4;
    public int i5;
    public int i6;

    public CalibrationInfo(int i1, int i2, int i3, int i4, int i5, int i6) {
        this.i1 = i1;
        this.i2 = i2;
        this.i3 = i3;
        this.i4 = i4;
        this.i5 = i5;
        this.i6 = i6;
    }

    @NonNull
    public String toString() {
        return "{i1=" + this.i1 + ", i2=" + this.i2 + ", i3=" + this.i3 + ", i4=" + this.i4 +
                ", i5=" + this.i5 + ", i6=" + this.i6 + "}";
    }
}
