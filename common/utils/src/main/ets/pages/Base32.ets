import { buffer } from "@kit.ArkTS";

export class Base32 {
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