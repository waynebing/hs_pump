package com.hesi.care.ble.pump.model;

/**
 * 配对码验证结果（协议 3.4.2）。
 */
public final class PumpPairingResult {

    public static final int CODE_SUCCESS = 1;
    public static final int CODE_WRONG_ONCE = 2;
    public static final int CODE_WRONG_TWICE = 3;

    public final int resultCode;

    public PumpPairingResult(int resultCode) {
        this.resultCode = resultCode;
    }

    public static boolean isSuccess(int resultCode) {
        return resultCode == CODE_SUCCESS;
    }

    public static boolean canRetry(int resultCode) {
        return resultCode == CODE_WRONG_ONCE;
    }

    public static boolean isFinalFailure(int resultCode) {
        return resultCode == CODE_WRONG_TWICE || (resultCode != CODE_SUCCESS && resultCode != CODE_WRONG_ONCE);
    }

    public boolean success() {
        return resultCode == CODE_SUCCESS;
    }

    @Override
    public String toString() {
        switch (resultCode) {
            case 1:
                return "Pairing{成功}";
            case 2:
                return "Pairing{错误1次}";
            case 3:
                return "Pairing{错误2次}";
            default:
                return "Pairing{code=" + resultCode + "}";
        }
    }
}
