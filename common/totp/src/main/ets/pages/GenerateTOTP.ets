/*
  文件说明：
  生成基于时间的一次性口令（TOTP，RFC 6238）的核心实现。负责将 Base32 密钥解码，
  结合时间步长计算计数器，通过 HMAC（SHA1/256/512）得到动态截取后的 OTP。
  使用组件：ArkTS Buffer、Crypto（间接调用 HMAC）、hilog 日志。
  生命周期：纯方法工具，无 UI 生命周期；被 UI 层以定时方式调用以刷新验证码。
*/

import { buffer } from '@kit.ArkTS';
import { Base32, Logger } from "utils";
import { GenerateHMAC } from "./GenerateHMAC";
import { hilog } from '@kit.PerformanceAnalysisKit';
import { Constants } from '../common/Constants';

const TAG: string = "GenerateTOTP"
const logger = new Logger(getContext(this))

// 左侧补齐：用于将 6/8 位 OTP 前导补零
function leftPad(str: string, len: number, padChar: string): string {
  return str.length >= len ? str : padChar.repeat(len - str.length) + str;
}

// TOTP 结果模型：包含验证码、步长与剩余时间，便于 UI 层直接消费。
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

// 生成基于时间的一次性口令（RFC 6238）：
// - 输入 Base32 密钥与算法、位数、周期
// - 使用 HMAC(算法) 计算动态截取
// - 返回当前周期内的验证码与剩余时间
export async function GenerateTOTP(
  secret: string,
  digits: number = 6,
  timeStep: number = 30,
  algorithm: string = "SHA1",
  epoch: number = Math.floor(Date.now() / 1000),
): Promise<TOTPItem> {
  // 核心步骤：
  // 1) Base32 解码密钥 → 原始字节
  const key = Base32.decodeToBase32(secret);
  const timeCounter = Math.floor(epoch / timeStep);
  const counterBuffer = buffer.alloc(8);
  counterBuffer.writeUInt32BE(0, 0);
  counterBuffer.writeUInt32BE(timeCounter, 4);

  try {
    // 2) 确保传入 HMAC 的是精确长度的 ArrayBuffer：复制到等长的 Uint8Array
    const keyExact = new Uint8Array(key.length);
    for (let i = 0; i < key.length; i++) {
      keyExact[i] = key[i];
    }

    const counterExact = new Uint8Array(counterBuffer.length);
    for (let i = 0; i < counterBuffer.length; i++) {
      counterExact[i] = counterBuffer[i];
    }

    // 3) 计算 HMAC(algorithm, key, counter)
    const hmacBytes = await GenerateHMAC(keyExact, counterExact, algorithm);
    const HMAC = buffer.from(hmacBytes);

    // 4) 动态截取：低 4 位作为偏移，取 4 字节并按 RFC 清除最高位
    const offset = HMAC[HMAC.length - 1] & 0x0f;
    const binaryCode =
      ((HMAC[offset] & 0x7f) << 24) |
        (HMAC[offset + 1] << 16) |
        (HMAC[offset + 2] << 8) |
      HMAC[offset + 3];

    // 5) 取模并补齐位数得到最终 OTP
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

// 获取当前周期剩余时间（秒），便于 UI 同步展示倒计时。
export function GetTOTPTimeInfo(
  timeStep: number = 30,
  epoch: number = Math.floor(Date.now() / 1000)
): number {
  const timeRemaining = timeStep - (epoch % timeStep);
  return timeRemaining;
}