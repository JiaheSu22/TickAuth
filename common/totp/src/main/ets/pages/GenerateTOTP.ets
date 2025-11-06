import { buffer } from '@kit.ArkTS';
import { Base32, Logger } from "utils";
import { GenerateHMAC } from "./GenerateHMAC";
import { hilog } from '@kit.PerformanceAnalysisKit';
import { Constants } from '../common/Constants';

const TAG: string = "GenerateTOTP"
const logger = new Logger(getContext(this))

function leftPad(str: string, len: number, padChar: string): string {
  return str.length >= len ? str : padChar.repeat(len - str.length) + str;
}

class TOTPItem {
  code: string;
  timeStep: number;
  timeRemaining: number;

  constructor(code: string, timeStep: number, timeRemaining: number) {
    this.code = code;
    this.timeStep = timeStep;
    this.timeRemaining = timeRemaining;
  }
}

export async function GenerateTOTP(
  secret: string,
  digits: number = 6,
  timeStep: number = 30,
  algorithm: string = "SHA1",
  epoch: number = Math.floor(Date.now() / 1000),
): Promise<TOTPItem> {
  const key = Base32.decodeToBase32(secret);
  const timeCounter = Math.floor(epoch / timeStep);
  const counterBuffer = buffer.alloc(8);
  counterBuffer.writeUInt32BE(0, 0);
  counterBuffer.writeUInt32BE(timeCounter, 4);

  try {
    // 确保传入 HMAC 的是精确长度的 ArrayBuffer：复制到等长的 Uint8Array
    const keyExact = new Uint8Array(key.length);
    for (let i = 0; i < key.length; i++) {
      keyExact[i] = key[i];
    }

    const counterExact = new Uint8Array(counterBuffer.length);
    for (let i = 0; i < counterBuffer.length; i++) {
      counterExact[i] = counterBuffer[i];
    }

    const hmacBytes = await GenerateHMAC(keyExact, counterExact, algorithm);
    const HMAC = buffer.from(hmacBytes);

    const offset = HMAC[HMAC.length - 1] & 0x0f;
    const binaryCode =
      ((HMAC[offset] & 0x7f) << 24) |
        (HMAC[offset + 1] << 16) |
        (HMAC[offset + 2] << 8) |
      HMAC[offset + 3];

    const otp = (binaryCode % 10 ** digits).toString();
    const paddedOtp = leftPad(otp, digits, '0');
    const timeRemaining = timeStep - (epoch % timeStep);
    hilog.info(Constants.DOMAIN, TAG, "GenerateTOTP Succeed")

    return new TOTPItem(paddedOtp, timeStep, timeRemaining);
  } catch (e) {
    logger.fatal(Constants.DOMAIN, TAG, "GenerateTOTP fatal: %{public}s", String(e))
    throw new Error('Failed to GenerateTOTP');
  }
}

export function GetTOTPTimeInfo(
  timeStep: number = 30,
  epoch: number = Math.floor(Date.now() / 1000)
): number {
  const timeRemaining = timeStep - (epoch % timeStep);
  return timeRemaining;
}