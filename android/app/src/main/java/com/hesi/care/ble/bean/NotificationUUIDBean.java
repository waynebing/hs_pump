package com.hesi.care.ble.bean;

import java.io.Serializable;
import java.util.UUID;

public class NotificationUUIDBean implements Serializable {
    private UUID mUUID;

    /**
     * 标志是notification或indication
     * true : notify;
     * false : indication
     */
    private boolean mIsNotify;

    public NotificationUUIDBean(UUID UUID, boolean isNotify) {
        mUUID = UUID;
        mIsNotify = isNotify;
    }

    public UUID getUUID() {
        return mUUID;
    }

    public boolean isNotify() {
        return mIsNotify;
    }
}
