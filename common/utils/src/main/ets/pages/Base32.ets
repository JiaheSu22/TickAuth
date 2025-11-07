/*
  文件说明：
  Base32 编解码工具，提供将 RFC 4648 Base32 字符串解码为字节序列的能力，
  是 TOTP/HMAC 等安全算法的基础输入步骤。对非法字符会抛出异常，调用者需处理。
  使用组件：ArkTS Buffer（@kit.ArkTS）。
  生命周期：纯工具类，无组件生命周期。
*/

import { buffer } from "@kit.ArkTS";

// Base32 工具：将 RFC 4648 Base32 字符串解码为字节数组
export class Base32 {
  // 将 Base32 字符串解码为 Buffer。
  // 说明：
  // - 清理空白/短横线/零宽字符；统一大写；去除末尾填充“=”
  // - 非法字符会抛出错误
  static decodeToBase32(base32: string): buffer.Buffer {
    const alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567";
    // 归一化：清理空白、短横线与零宽字符，统一大写；兼容常见拷贝粘贴导致的不可见字符
    const normalized = base32
      .replace(/[\s\-\u200B\u200C\u200D\uFEFF]/g, "")
      .toUpperCase();
    const base32Cleaned = normalized.replace(/=+$/, "");
    let bits = "";
    for (const char of base32Cleaned) {
      const index = alphabet.indexOf(char);
      if (index === -1) {
        throw new Error("Invalid Base32 character.");
      }
      bits += index.toString(2).padStart(5, "0");
    }
    const bytes: number[] = [];
    for (let i = 0; i < bits.length; i += 8) {
      bytes.push(parseInt(bits.substring(i, i + 8).padEnd(8, "0"), 2));
    }
    return buffer.from(bytes);
  }
}