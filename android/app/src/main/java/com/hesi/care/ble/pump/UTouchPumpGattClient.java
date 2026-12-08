package com.hesi.care.ble.pump;

import android.annotation.SuppressLint;
import android.bluetooth.BluetoothDevice;
import android.bluetooth.BluetoothGatt;
import android.bluetooth.BluetoothGattCallback;
import android.bluetooth.BluetoothGattCharacteristic;
import android.bluetooth.BluetoothGattDescriptor;
import android.bluetooth.BluetoothGattService;
import android.bluetooth.BluetoothProfile;
import android.content.Context;
import android.os.Handler;
import android.os.Looper;

import com.hesi.care.ble.pump.PumpConnectionState;
import com.hesi.care.ble.pump.util.PumpByteUtil;
import android.util.Log;

import java.util.ArrayDeque;
import java.util.Arrays;

/**
 * uAP_550S 胰岛素泵 BLE 客户端。
 * <p>
 * 协议要求：上一条查询/控制指令未完成时不得下发下一条。{@link #sendHostCommand(int, byte[])}
 * 在鉴权后对指令做串行排队：历史类指令需收到 {@link UTouchPumpConstants#CMD_HISTORY_DONE} 后再发下一条；
 * 其它指令在收到首条泵侧明文应答后再发下一条；{@link UTouchPumpConstants#CMD_HOST_DISCONNECT} 仍立即下发。
 */
@SuppressLint("MissingPermission")
public class UTouchPumpGattClient {

    private static final String TAG = "UTouchPumpGatt";

    private final Context mContext;
    private BluetoothGatt mGatt;
    private BluetoothGattCharacteristic mCommChar;
    private byte[] mSessionKey;
    private Integer mSavedPairingCode;
    private Integer mPendingPairingCode;

    private final PumpBleProtocols.NotifyPipeline mCipherPlainPipeline = PumpBleProtocols.newNotifyPipeline();
    final PumpSessionAuth mAuthState = new PumpSessionAuth();

    private final ArrayDeque<byte[]> mWriteQueue = new ArrayDeque<>();
    private boolean mWriteBusy;

    /**
     * 鉴权后主机查询/控制指令串行（与协议「上一条完成再发下一条」一致）
     */
    private final ArrayDeque<PendingHostSend> mHostCmdQueue = new ArrayDeque<>();
    private final Object mSerializeLock = new Object();
    private boolean mAwaitingProtocolAck;
    private boolean mPendingExpectsHistoryDone;
    private int mPendingHostCmd16 = -1;

    private Listener mListener;

    private static final long PROTOCOL_ACK_TIMEOUT_MS = 20_000L;
    /**
     * 0x0293 逐条上传可能较多，等待 batchEnd 时使用更长超时
     */
    private static final long INDEXED_HISTORY_ACK_TIMEOUT_MS = 60_000L;

    private final Runnable mProtocolAckTimeout = () -> {
        int timedCmd;
        Listener listener = mListener;
        synchronized (mSerializeLock) {
            if (!mAwaitingProtocolAck) {
                return;
            }
            timedCmd = mPendingHostCmd16;
            Log.w(TAG, "protocol ack timeout, drop pending cmd=0x" + PumpTransportUtil.formatCmdHex(timedCmd));
            if (!mHostCmdQueue.isEmpty()) {
                mHostCmdQueue.pollFirst();
            }
            mAwaitingProtocolAck = false;
            mPendingHostCmd16 = -1;
        }
        if (listener != null && timedCmd >= 0) {
            listener.onHostCommandFinished(timedCmd);
        }
        dispatchNextSerializedHostCommand();
    };

    private static final class PendingHostSend {
        final int cmd16;
        final byte[] afterCmd;

        PendingHostSend(int cmd16, byte[] afterCmd) {
            this.cmd16 = cmd16;
            this.afterCmd = afterCmd;
        }
    }

    private enum Phase {
        IDLE,
        /**
         * connectGatt 已发起，等待 GATT STATE_CONNECTED
         */
        CONNECTING,
        MTU,
        DISCOVER,
        READ_KEY,
        ENABLE_NOTIFY,
        SESSION
    }

    private Phase mPhase = Phase.IDLE;
    /**
     * MTU 协商后的 discoverServices 是否已触发（避免 fallback 与 onMtuChanged 重复/乱序）
     */
    private boolean mPostMtuStarted;
    private int mReadKeyAttempts;

    private static final int REQUEST_MTU = 247;
    /**
     * 部分机型 onMtuChanged 较慢；仅作兜底，且与 onMtuChanged 共用幂等入口
     */
    private static final long MTU_FALLBACK_MS = 3000L;
    private static final long READ_KEY_TIMEOUT_MS = 8_000L;
    /**
     * connectGatt 后若长时间未进入 CONNECTED，主动断开以便重试
     */
    private static final long GATT_CONNECT_TIMEOUT_MS = 30_000L;

    private long mConnectStartedMs;
    private final Handler mHandler = new Handler(Looper.getMainLooper());
    private final Runnable mReadKeyTimeout = this::onReadKeyTimeout;
    private final Runnable mMtuFallback = () -> {
        Log.w(TAG, "MTU callback timeout, proceed with discoverServices");
        startPostMtuFlow(mGatt);
    };
    private final Runnable mConnectTimeout = () -> {
        if (mPhase == Phase.CONNECTING) {
            Log.w(TAG, "GATT connect timeout");
            onErr("connect timeout");
        }
    };

    private final PumpBleProtocols.PlainFrameConsumer mPlainFrameConsumer = frame -> {
        UtouchPumpInboundRouter.routePlainFrame(frame, mListener, mAuthState);
        onInboundPlainFrameMaybeCompletePending(frame);
    };

    public interface Listener {
        void onConnectionState(PumpConnectionState state, String address);

        /**
         * 读特征派生会话密钥后（每次连接成功读取后回调一次）
         */
        void onSessionKeyDerived(byte[] sessionKey16);

        void onPairingCodeRequired();

        /**
         * @param result 1 成功；2 错 1 次；3 错 2 次
         */
        void onPairingCodeResult(int result);

        void onSessionReady();

        /**
         * 串行队列中一条主机指令已完成（历史类对应 {@link UTouchPumpConstants#CMD_HISTORY_DONE} 前的查询指令）。
         */
        void onHostCommandFinished(int completedCmd16);

        void onPlainFrame(byte[] frame);

        void onError(String message);
    }

    public UTouchPumpGattClient(Context context) {
        mContext = context.getApplicationContext();
    }

    public void setListener(Listener listener) {
        mListener = listener;
    }

    public void connect(BluetoothDevice device, Integer savedSixDigitPairingCodeOrNull) {
        if (device == null) {
            return;
        }
        resetSession();
        mSavedPairingCode = savedSixDigitPairingCodeOrNull;
        mAuthState.awaitingPairingInput = savedSixDigitPairingCodeOrNull == null;
        mAuthState.authenticated = false;
        Log.i(TAG, "connectGatt device=" + device.getAddress() + " savedPairingCode=" + formatPairingCodeForLog(
                savedSixDigitPairingCodeOrNull));
        mPhase = Phase.CONNECTING;
        mConnectStartedMs = System.currentTimeMillis();
        notifyConn(PumpConnectionState.CONNECTING, device.getAddress());
        closeGattQuietly();
        mHandler.removeCallbacks(mConnectTimeout);
        mHandler.postDelayed(mConnectTimeout, GATT_CONNECT_TIMEOUT_MS);
        mGatt = device.connectGatt(mContext, false, mCallback, BluetoothDevice.TRANSPORT_LE);
    }

    public void disconnect() {
        disconnectAndClose();
    }

    /**
     * 立即断开并释放 GATT，避免绑定页重复连接时与旧客户端冲突。
     */
    public void disconnectAndClose() {
        mHandler.removeCallbacks(mMtuFallback);
        mHandler.removeCallbacks(mConnectTimeout);
        mHandler.removeCallbacks(mProtocolAckTimeout);
        mHandler.removeCallbacks(mReadKeyTimeout);
        if (mGatt != null) {
            try {
                mGatt.disconnect();
            } catch (Exception ignored) {
            }
            closeGattQuietly();
        }
        resetSession();
    }

    public void disconnectByPumpCommand() {
        if (mSessionKey == null || mCommChar == null || mGatt == null) {
            disconnect();
            return;
        }
        enqueueOutbound(PumpBleProtocols.hostDisconnect());
        mGatt.disconnect();
    }

    public void submitPairingCode(int sixDigitDecimal) {
        if (sixDigitDecimal < 0 || sixDigitDecimal > 999_999) {
            if (mListener != null) {
                mListener.onError("pairing code must be 0..999999");
            }
            return;
        }
        mPendingPairingCode = sixDigitDecimal;
        flushPendingPairingCode();
    }

    /** 配对码错 1 次（可重试）：清除自动提交的缓存码，等待用户重新输入。 */
    public void prepareForPairingRetry() {
        mSavedPairingCode = null;
        mPendingPairingCode = null;
        mAuthState.awaitingPairingInput = true;
        mAuthState.authenticated = false;
    }

    private void flushPendingPairingCode() {
        if (mPendingPairingCode == null || mSessionKey == null || mPhase != Phase.SESSION) {
            return;
        }
        int code = mPendingPairingCode;
        mPendingPairingCode = null;
        enqueueOutbound(PumpBleProtocols.pairingCode(code));
    }

    public void sendHostCommand(int cmd16, byte[] afterCmd) {
        if (!mAuthState.authenticated || mSessionKey == null) {
            Log.w(TAG, "sendHostCommand skipped: not authenticated");
            return;
        }
        if (cmd16 == UTouchPumpConstants.CMD_HOST_DISCONNECT) {
            synchronized (mSerializeLock) {
                mHostCmdQueue.clear();
                mAwaitingProtocolAck = false;
                mPendingHostCmd16 = -1;
                mHandler.removeCallbacks(mProtocolAckTimeout);
            }
            enqueueOutbound(PumpBleProtocols.hostDisconnect());
            return;
        }
        byte[] copy = afterCmd == null ? null : Arrays.copyOf(afterCmd, afterCmd.length);
        synchronized (mSerializeLock) {
            if (mAwaitingProtocolAck && mPendingHostCmd16 == cmd16) {
                Log.w(TAG, "sendHostCommand skipped: already awaiting cmd=0x"
                        + PumpTransportUtil.formatCmdHex(cmd16));
                return;
            }
            mHostCmdQueue.addLast(new PendingHostSend(cmd16, copy));
            Log.i(TAG, "sendHostCommand queued cmd=0x" + PumpTransportUtil.formatCmdHex(cmd16) + " queueSize="
                    + mHostCmdQueue.size());
        }
        dispatchNextSerializedHostCommand();
    }

    /**
     * 用户高优先级指令（暂停/保存预设等）下发前：丢弃尚未完成的同步/查询排队，避免长时间等待前序指令超时。
     */
    public void clearPendingHostCommands() {
        synchronized (mSerializeLock) {
            mHandler.removeCallbacks(mProtocolAckTimeout);
            mHostCmdQueue.clear();
            mAwaitingProtocolAck = false;
            mPendingHostCmd16 = -1;
            mPendingExpectsHistoryDone = false;
            Log.i(TAG, "clearPendingHostCommands: flushed host cmd queue");
        }
    }

    public boolean isReady() {
        return mAuthState.authenticated && mSessionKey != null && mPhase == Phase.SESSION;
    }

    /**
     * GATT 已发起连接或鉴权握手进行中，尚未进入可发业务指令的会话阶段。
     */
    public boolean isConnecting() {
        return mPhase != Phase.IDLE && !isReady();
    }

    /**
     * 连接/鉴权超过 {@code timeoutMs} 仍未 ready，视为卡住。
     */
    public boolean isConnectStalled(long timeoutMs) {
        if (mPhase == Phase.IDLE || isReady() || mConnectStartedMs <= 0) {
            return false;
        }
        return System.currentTimeMillis() - mConnectStartedMs >= timeoutMs;
    }

    public byte[] getSessionKey() {
        return mSessionKey == null ? null : Arrays.copyOf(mSessionKey, mSessionKey.length);
    }

    private void resetSession() {
        mHandler.removeCallbacks(mMtuFallback);
        mHandler.removeCallbacks(mConnectTimeout);
        mHandler.removeCallbacks(mReadKeyTimeout);
        mPhase = Phase.IDLE;
        mConnectStartedMs = 0L;
        mPostMtuStarted = false;
        mReadKeyAttempts = 0;
        mPendingPairingCode = null;
        mSessionKey = null;
        mCommChar = null;
        mCipherPlainPipeline.reset();
        synchronized (mWriteQueue) {
            mWriteQueue.clear();
            mWriteBusy = false;
        }
        synchronized (mSerializeLock) {
            mHostCmdQueue.clear();
            mAwaitingProtocolAck = false;
            mPendingHostCmd16 = -1;
        }
        mHandler.removeCallbacks(mProtocolAckTimeout);
    }

    private void scheduleReadKeyTimeout() {
        mHandler.removeCallbacks(mReadKeyTimeout);
        mHandler.postDelayed(mReadKeyTimeout, READ_KEY_TIMEOUT_MS);
    }

    private void onReadKeyTimeout() {
        if (mPhase != Phase.READ_KEY || mGatt == null || mCommChar == null) {
            return;
        }
        if (mReadKeyAttempts < 2) {
            mReadKeyAttempts++;
            Log.w(TAG, "read key timeout, retry attempt=" + mReadKeyAttempts);
            mGatt.readCharacteristic(mCommChar);
            scheduleReadKeyTimeout();
            return;
        }
        onErr("read key timeout");
    }

    /**
     * MTU 协商完成（或超时兜底）后进入服务发现，保证只执行一次。
     */
    private synchronized void startPostMtuFlow(BluetoothGatt gatt) {
        if (gatt == null) {
            return;
        }
        mHandler.removeCallbacks(mMtuFallback);
        if (mPostMtuStarted) {
            Log.i(TAG, "startPostMtuFlow: already started, phase=" + mPhase);
            return;
        }
        if (mPhase != Phase.MTU) {
            Log.w(TAG, "startPostMtuFlow: ignore, phase=" + mPhase);
            return;
        }
        mPostMtuStarted = true;
        mPhase = Phase.DISCOVER;
        Log.i(TAG, "discoverServices after mtu");
        gatt.discoverServices();
    }

    private void closeGattQuietly() {
        if (mGatt != null) {
            try {
                mGatt.close();
            } catch (Exception ignored) {
            }
            mGatt = null;
        }
    }

    private void notifyConn(PumpConnectionState s, String mac) {
        if (mListener != null) {
            mListener.onConnectionState(s, mac);
        }
    }

    private void notifySessionKey() {
        if (mListener != null && mSessionKey != null) {
            mListener.onSessionKeyDerived(Arrays.copyOf(mSessionKey, mSessionKey.length));
        }
    }

    private final BluetoothGattCallback mCallback = new BluetoothGattCallback() {
        @Override
        public void onConnectionStateChange(BluetoothGatt gatt, int status, int newState) {
            if (newState == BluetoothProfile.STATE_CONNECTED) {
                Log.i(TAG, "connected status=" + status);
                mHandler.removeCallbacks(mConnectTimeout);
                mPhase = Phase.MTU;
                notifyConn(PumpConnectionState.CONNECTED, gatt.getDevice().getAddress());
                mPostMtuStarted = false;
                Log.i(TAG, "requestMtu " + REQUEST_MTU);
                gatt.requestMtu(REQUEST_MTU);
                mHandler.removeCallbacks(mMtuFallback);
                mHandler.postDelayed(mMtuFallback, MTU_FALLBACK_MS);
            } else if (newState == BluetoothProfile.STATE_DISCONNECTED) {
                Log.i(TAG, "disconnected status=" + status);
                mHandler.removeCallbacks(mMtuFallback);
                resetSession();
                notifyConn(PumpConnectionState.DISCONNECTED, gatt.getDevice().getAddress());
                closeGattQuietly();
            }
        }

        @Override
        public void onMtuChanged(BluetoothGatt gatt, int mtu, int status) {
            Log.i(TAG, "onMtuChanged mtu=" + mtu + " status=" + status + " phase=" + mPhase);
            if (mPhase != Phase.MTU) {
                return;
            }
            if (status != BluetoothGatt.GATT_SUCCESS) {
                Log.w(TAG, "MTU negotiate fail, use default MTU and continue");
            }
            startPostMtuFlow(gatt);
        }

        @Override
        public void onServicesDiscovered(BluetoothGatt gatt, int status) {
            Log.i(TAG, "onServicesDiscovered status=" + status);
            if (status != BluetoothGatt.GATT_SUCCESS || mPhase != Phase.DISCOVER) {
                onErr("discover fail " + status);
                return;
            }
            BluetoothGattService svc = gatt.getService(UTouchPumpConstants.SERVICE_UUID);
            if (svc == null) {
                onErr("service 4D35 not found");
                return;
            }
            mCommChar = svc.getCharacteristic(UTouchPumpConstants.CHARACTERISTIC_UUID);
            if (mCommChar == null) {
                onErr("ffe8 not found");
                return;
            }
            Log.i(TAG, "read obfuscated key");
            mPhase = Phase.READ_KEY;
            mReadKeyAttempts = 1;
            scheduleReadKeyTimeout();
            gatt.readCharacteristic(mCommChar);
        }

        @Override
        public void onCharacteristicRead(BluetoothGatt gatt, BluetoothGattCharacteristic ch, int status) {
            if (mPhase != Phase.READ_KEY || !UTouchPumpConstants.CHARACTERISTIC_UUID.equals(ch.getUuid())) {
                return;
            }
            mHandler.removeCallbacks(mReadKeyTimeout);
            if (status != BluetoothGatt.GATT_SUCCESS) {
                onErr("read key fail " + status);
                return;
            }
            byte[] obfuscated = ch.getValue();
            Log.i(TAG, "read key " + (obfuscated == null ? ("len=0") : ("hex=" + PumpByteUtil.bytesToHexString(obfuscated))));
            if (obfuscated == null || obfuscated.length < UTouchPumpConstants.OBFUSCATED_KEY_LEN) {
                onErr("obfuscated key length invalid");
                return;
            }
            Log.i(TAG, "derive session key");
            mSessionKey = PumpBleProtocols.CRYPTO.deriveSessionKeyFromObfuscated(obfuscated);
            if (mSessionKey == null) {
                onErr("generateKey failed");
                return;
            }
            notifySessionKey();

            mPhase = Phase.ENABLE_NOTIFY;
            Log.i(TAG, "enable notify");
            gatt.setCharacteristicNotification(mCommChar, true);
            BluetoothGattDescriptor dsc = mCommChar.getDescriptor(UTouchPumpConstants.DESCRIPTOR_UUID);
            if (dsc == null) {
                onErr("descriptor missing");
                return;
            }
            dsc.setValue(BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE);
            Log.i(TAG, "write descriptor");
            gatt.writeDescriptor(dsc);
        }

        @Override
        public void onDescriptorWrite(BluetoothGatt gatt, BluetoothGattDescriptor descriptor, int status) {
            if (mPhase != Phase.ENABLE_NOTIFY || !UTouchPumpConstants.DESCRIPTOR_UUID.equals(descriptor.getUuid())) {
                return;
            }
            if (status != BluetoothGatt.GATT_SUCCESS) {
                onErr("enable notify fail " + status);
                return;
            }
            Log.i(TAG, "notify enabled, start auth");
            mPhase = Phase.SESSION;
            if (mPendingPairingCode != null) {
                Log.i(TAG, "auth: flush pending pairing code");
                flushPendingPairingCode();
            } else if (mSavedPairingCode != null) {
                Log.i(TAG, "reconnect auth: submit saved pairing code=" + formatPairingCodeForLog(mSavedPairingCode));
                enqueueOutbound(PumpBleProtocols.pairingCode(mSavedPairingCode));
            } else {
                Log.i(TAG, "reconnect auth: no saved pairing code, request pairing");
                enqueueOutbound(PumpBleProtocols.pairingRequest());
            }
        }

        @Override
        public void onCharacteristicWrite(BluetoothGatt gatt, BluetoothGattCharacteristic characteristic, int status) {
            Log.i(TAG, "write done status=" + status + ", value=" + PumpByteUtil.bytesToHexString(characteristic.getValue()));
            synchronized (mWriteQueue) {
                if (!mWriteQueue.isEmpty()) {
                    mWriteQueue.pollFirst();
                }
                mWriteBusy = false;
                pumpWriteQueueLocked();
            }
        }

        @Override
        public void onCharacteristicChanged(BluetoothGatt gatt, BluetoothGattCharacteristic characteristic) {
            if (!UTouchPumpConstants.CHARACTERISTIC_UUID.equals(characteristic.getUuid())) {
                return;
            }
            byte[] cipher = characteristic.getValue();
            Log.i(TAG, "notify cipher=" + (cipher == null ? "null" : PumpByteUtil.bytesToHexString(cipher)));
            if (cipher == null || cipher.length == 0) {
                return;
            }

            if (!mCipherPlainPipeline.feedCipherChunk(mSessionKey, cipher, mPlainFrameConsumer)) {
                onErr("cipher pipeline decrypt failed");
            }
        }
    };

    private static boolean expectsHistoryStreamDone(int cmd16) {
        switch (cmd16) {
            case UTouchPumpConstants.CMD_HISTORY_RECENT_BOLUS_2H:
            case UTouchPumpConstants.CMD_HISTORY_RECENT_TEMP_5H:
            case UTouchPumpConstants.CMD_HISTORY_LARGE_BOLUS:
            case UTouchPumpConstants.CMD_HISTORY_TEMP_BASAL:
            case UTouchPumpConstants.CMD_HISTORY_CHANGE_MED:
            case UTouchPumpConstants.CMD_HISTORY_DAILY_TOTAL:
            case UTouchPumpConstants.CMD_HISTORY_ALARM:
            case UTouchPumpConstants.CMD_QUERY_HISTORY_FROM_INDEX:
                return true;
            default:
                return false;
        }
    }

    private void dispatchNextSerializedHostCommand() {
        int cmd16;
        byte[] afterCmd;
        synchronized (mSerializeLock) {
            if (mAwaitingProtocolAck) {
                return;
            }
            if (mHostCmdQueue.isEmpty()) {
                return;
            }
            PendingHostSend head = mHostCmdQueue.peekFirst();
            mAwaitingProtocolAck = true;
            mPendingExpectsHistoryDone = expectsHistoryStreamDone(head.cmd16);
            mPendingHostCmd16 = head.cmd16;
            cmd16 = head.cmd16;
            afterCmd = head.afterCmd;
        }
        scheduleProtocolAckTimeout(cmd16);
        Log.i(TAG, "dispatch serialized host cmd=0x" + PumpTransportUtil.formatCmdHex(cmd16) + " awaitHistoryDone="
                + mPendingExpectsHistoryDone);
        enqueueOutbound(PumpBleProtocols.hostCommand(cmd16, afterCmd));
    }

    private void scheduleProtocolAckTimeout(int pendingCmd16) {
        long timeoutMs = pendingCmd16 == UTouchPumpConstants.CMD_QUERY_HISTORY_FROM_INDEX ? INDEXED_HISTORY_ACK_TIMEOUT_MS :
                PROTOCOL_ACK_TIMEOUT_MS;
        mHandler.removeCallbacks(mProtocolAckTimeout);
        mHandler.postDelayed(mProtocolAckTimeout, timeoutMs);
    }

    private void bumpProtocolAckTimeout() {
        int pending;
        synchronized (mSerializeLock) {
            if (!mAwaitingProtocolAck) {
                return;
            }
            pending = mPendingHostCmd16;
        }
        scheduleProtocolAckTimeout(pending);
    }

    private void onInboundPlainFrameMaybeCompletePending(byte[] frame) {
        if (frame == null || frame.length < 6) {
            return;
        }
        if (!mAuthState.authenticated) {
            return;
        }
        boolean unlock = false;
        synchronized (mSerializeLock) {
            if (!mAwaitingProtocolAck) {
                return;
            }
            int respCmd = UTouchPumpFrame.readCommand(frame);
            if (mPendingExpectsHistoryDone) {
                if (mPendingHostCmd16 == UTouchPumpConstants.CMD_QUERY_HISTORY_FROM_INDEX
                        && respCmd == UTouchPumpConstants.CMD_QUERY_HISTORY_FROM_INDEX) {
                    if (PumpTransportUtil.isIndexedHistoryStreamBatchEnd(frame)) {
                        unlock = true;
                        Log.i(TAG, "protocol ack: 0293 4.9.4 upload complete for pending indexed history");
                    } else {
                        bumpProtocolAckTimeout();
                    }
                } else {
                    unlock = respCmd == UTouchPumpConstants.CMD_HISTORY_DONE;
                    if (unlock) {
                        Log.i(TAG,
                                "protocol ack: HISTORY_DONE for pending 0x" + PumpTransportUtil.formatCmdHex(mPendingHostCmd16));
                    }
                }
            } else {
                boolean pumpAck =
                        PumpTransportUtil.isPumpResponseFrame(frame) && respCmd != UTouchPumpConstants.CMD_PAIR_REQUEST
                                && respCmd != UTouchPumpConstants.CMD_PAIR_CODE;
                // 4.9.1 索引查询等：同指令回显且 res 未必为 0xF2（实机常见 res=0x00）
                boolean cmdEcho = respCmd == mPendingHostCmd16;
                unlock = pumpAck || cmdEcho;
                if (unlock) {
                    Log.i(TAG,
                            "protocol ack: cmd=0x" + PumpTransportUtil.formatCmdHex(respCmd) + (cmdEcho ? " (echo)" : " (pump)")
                                    + " completes pending 0x" + PumpTransportUtil.formatCmdHex(mPendingHostCmd16));
                }
            }
            if (!unlock) {
                return;
            }
            int completedCmd = mPendingHostCmd16;
            mHandler.removeCallbacks(mProtocolAckTimeout);
            if (!mHostCmdQueue.isEmpty()) {
                mHostCmdQueue.pollFirst();
            }
            mAwaitingProtocolAck = false;
            mPendingHostCmd16 = -1;
            if (mListener != null && completedCmd >= 0) {
                mListener.onHostCommandFinished(completedCmd);
            }
        }
        dispatchNextSerializedHostCommand();
    }

    private void enqueueOutbound(PumpBleProtocols.OutboundOperation operation) {
        if (mCommChar == null || mGatt == null || mSessionKey == null) {
            Log.e(TAG, "enqueue skip: not ready op=" + operation.operationName());
            return;
        }
        byte[] plain = operation.buildPlainFrame(PumpBleProtocols.FRAMES);
        Log.i(TAG, operation.operationName() + " plain=" + PumpByteUtil.bytesToHexString(plain));
        byte[] cipher = PumpBleProtocols.CRYPTO.encryptAesEcb(mSessionKey, plain);
        if (cipher == null) {
            onErr("encrypt fail");
            return;
        }
        Log.i(TAG, operation.operationName() + " cipherLen=" + cipher.length);
        synchronized (mWriteQueue) {
            mWriteQueue.addLast(cipher);
            pumpWriteQueueLocked();
        }
    }

    private void pumpWriteQueueLocked() {
        if (mWriteBusy || mGatt == null || mCommChar == null) {
            return;
        }
        byte[] next = mWriteQueue.peekFirst();
        if (next == null) {
            return;
        }
        mWriteBusy = true;
        mCommChar.setValue(next);
        boolean ok = mGatt.writeCharacteristic(mCommChar);
        if (!ok) {
            Log.e(TAG, "writeCharacteristic returned false");
            mWriteBusy = false;
            mWriteQueue.pollFirst();
        }
    }

    private void onErr(String msg) {
        Log.e(TAG, msg);
        if (mListener != null) {
            mListener.onError(msg);
        }
        disconnect();
    }

    private static String formatPairingCodeForLog(Integer code) {
        return code == null ? "(none)" : String.format("%06d", code);
    }
}
