package com.hesi.care.ble.pump;

import android.util.Log;

import java.io.ByteArrayOutputStream;
import java.util.Arrays;

/**
 * BLE 传输层协议适配：帧编解码、AES 流水线、主机下发操作（原 {@code protocol} 包内多接口/实现类合并）。
 */
public final class PumpBleProtocols {

    private PumpBleProtocols() {
    }

    /** 明文帧组包 / 切帧 / 读指令字 */
    public interface FrameCodec {
        byte[] buildHostPlainFrame(int cmd16, byte[] afterCmd);

        byte[] buildPairingRequest();

        byte[] buildPairingCodeFrame(int sixDigitDecimalCode);

        byte[] buildHostDisconnect();

        int completeFrameLength(byte[] buf, int offset, int len);

        byte[] sliceFrame(byte[] buf, int offset, int frameLen);

        int readCommandLe(byte[] frame);

        int readCommand(byte[] frame);
    }

    /** 密钥派生 + AES-ECB */
    public interface Crypto {
        byte[] deriveSessionKeyFromObfuscated(byte[] obfuscated64OrMore);

        byte[] encryptAesEcb(byte[] key16, byte[] plain);

        byte[] decryptAesEcbBlock(byte[] key16, byte[] cipher16);
    }

    public interface PlainFrameConsumer {
        void onCompletePlainFrame(byte[] frame);
    }

    public interface NotifyPipeline {
        void reset();

        boolean feedCipherChunk(byte[] sessionKey16, byte[] chunk, PlainFrameConsumer consumer);
    }

    public interface OutboundOperation {
        String operationName();

        byte[] buildPlainFrame(FrameCodec codec);
    }

    public static final FrameCodec FRAMES = new FrameCodec() {
        @Override
        public byte[] buildHostPlainFrame(int cmd16, byte[] afterCmd) {
            return UTouchPumpFrame.buildHostPlainFrame(cmd16, afterCmd);
        }

        @Override
        public byte[] buildPairingRequest() {
            return UTouchPumpFrame.buildPairingRequest();
        }

        @Override
        public byte[] buildPairingCodeFrame(int sixDigitDecimalCode) {
            return UTouchPumpFrame.buildPairingCodeFrame(sixDigitDecimalCode);
        }

        @Override
        public byte[] buildHostDisconnect() {
            return UTouchPumpFrame.buildHostDisconnect();
        }

        @Override
        public int completeFrameLength(byte[] buf, int offset, int len) {
            if (offset != 0) {
                throw new IllegalArgumentException("codec expects plain buffer from offset 0");
            }
            return UTouchPumpFrame.indexOfCompleteFrame(buf, len);
        }

        @Override
        public byte[] sliceFrame(byte[] buf, int offset, int frameLen) {
            return UTouchPumpFrame.sliceFrame(buf, offset, frameLen);
        }

        @Override
        public int readCommandLe(byte[] frame) {
            return UTouchPumpFrame.readCommandLe(frame);
        }

        @Override
        public int readCommand(byte[] frame) {
            return UTouchPumpFrame.readCommand(frame);
        }
    };

    public static final Crypto CRYPTO = new Crypto() {
        @Override
        public byte[] deriveSessionKeyFromObfuscated(byte[] obfuscated64OrMore) {
            return UTouchPumpCrypto.generateKey(obfuscated64OrMore);
        }

        @Override
        public byte[] encryptAesEcb(byte[] key16, byte[] plain) {
            return UTouchPumpCrypto.aesEcbEncrypt(key16, plain);
        }

        @Override
        public byte[] decryptAesEcbBlock(byte[] key16, byte[] cipher16) {
            return UTouchPumpCrypto.aesEcbDecrypt(key16, cipher16);
        }
    };

    public static NotifyPipeline newNotifyPipeline() {
        return new NotifyPipelineImpl();
    }

    public static OutboundOperation pairingRequest() {
        return new OutboundOperation() {
            @Override
            public String operationName() {
                return "PAIR_REQUEST";
            }

            @Override
            public byte[] buildPlainFrame(FrameCodec codec) {
                return codec.buildPairingRequest();
            }
        };
    }

    public static OutboundOperation pairingCode(int sixDigitDecimalCode) {
        return new OutboundOperation() {
            @Override
            public String operationName() {
                return "PAIR_CODE";
            }

            @Override
            public byte[] buildPlainFrame(FrameCodec codec) {
                return codec.buildPairingCodeFrame(sixDigitDecimalCode);
            }
        };
    }

    public static OutboundOperation hostDisconnect() {
        return new OutboundOperation() {
            @Override
            public String operationName() {
                return "HOST_DISCONNECT";
            }

            @Override
            public byte[] buildPlainFrame(FrameCodec codec) {
                return codec.buildHostDisconnect();
            }
        };
    }

    public static OutboundOperation hostCommand(int cmd16, byte[] afterCmd) {
        return new OutboundOperation() {
            @Override
            public String operationName() {
                return "HOST_CMD_0x" + PumpTransportUtil.formatCmdHex(cmd16);
            }

            @Override
            public byte[] buildPlainFrame(FrameCodec codec) {
                return codec.buildHostPlainFrame(cmd16, afterCmd);
            }
        };
    }

    private static final class NotifyPipelineImpl implements NotifyPipeline {
        private static final String TAG = "PumpPipeline";

        private final ByteArrayOutputStream cipherBuffer = new ByteArrayOutputStream();
        private byte[] plainBuffer = new byte[0];

        @Override
        public void reset() {
            cipherBuffer.reset();
            plainBuffer = new byte[0];
        }

        @Override
        public boolean feedCipherChunk(byte[] sessionKey16, byte[] chunk, PlainFrameConsumer consumer) {
            if (sessionKey16 == null) {
                Log.w(TAG, "notify: session key null, skip chunk");
                return true;
            }

            if (chunk == null || chunk.length == 0) {
                return true;
            }

            cipherBuffer.write(chunk, 0, chunk.length);
            byte[] all = cipherBuffer.toByteArray();
            int take = (all.length / 16) * 16;
            if (take <= 0) {
                Log.i(TAG, "notify: buffered cipher=" + all.length + " waiting for 16-byte block");
                return true;
            }
            byte[] decryptBuf = Arrays.copyOf(all, take);
            cipherBuffer.reset();
            if (all.length > take) {
                cipherBuffer.write(all, take, all.length - take);
            }
            Log.i(TAG, "decrypt " + (take / 16) + " block(s), leftover cipher=" + cipherBuffer.size());
            for (int o = 0; o + 16 <= decryptBuf.length; o += 16) {
                byte[] block = Arrays.copyOfRange(decryptBuf, o, o + 16);
                byte[] plain = CRYPTO.decryptAesEcbBlock(sessionKey16, block);
                if (plain == null) {
                    Log.e(TAG, "AES decrypt failed at offset " + o);
                    return false;
                }
                appendPlain(plain);
            }
            drainCompleteFrames(consumer);
            return true;
        }

        private void appendPlain(byte[] chunk) {
            byte[] n = new byte[plainBuffer.length + chunk.length];
            System.arraycopy(plainBuffer, 0, n, 0, plainBuffer.length);
            System.arraycopy(chunk, 0, n, plainBuffer.length, chunk.length);
            plainBuffer = n;
        }

        private void drainCompleteFrames(PlainFrameConsumer consumer) {
            while (true) {
                int[] span = UTouchPumpFrame.findFirstCompleteFrameSpan(plainBuffer, plainBuffer.length);
                if (span == null) {
                    break;
                }
                int start = span[0];
                int flen = span[1];
                if (start > 0) {
                    Log.w(TAG, "plain: skip " + start + " byte(s) before 7E7E (AES block alignment)");
                }
                byte[] frame = FRAMES.sliceFrame(plainBuffer, start, flen);
                plainBuffer = Arrays.copyOfRange(plainBuffer, start + flen, plainBuffer.length);
                Log.i(TAG, "plain frame complete len=" + flen + " start=" + start);
                consumer.onCompletePlainFrame(frame);
            }
        }
    }
}
