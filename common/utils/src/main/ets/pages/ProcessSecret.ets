/*
  文件说明：
  otpauth 参数解析工具。支持从二维码结果或纯文本中提取 TOTP 相关参数
  （secret/issuer/algorithm/digits/period），并提供字节编解码转换函数。
  使用组件：ArkTS JSON 与 TextEncoder/TextDecoder。
  生命周期：纯工具类，无 UI 生命周期。
*/

import { JSON, util } from "@kit.ArkTS"

// Consider using @ohos.url
// otpauth 参数结构：兼容常见查询参数键
export interface ISecretParams {
  secret: string;
  algorithm: string;
  digits: number;
  period: number;
  issuer: string;
}

// 解析 otpauth 输入：
// - 若包含 query（secret/issuer/algorithm/digits/period），逐项解码填充
// - 否则视作纯密钥字符串（去空格）
export function ProcessSecret(input: string): ISecretParams {
  const params: ISecretParams = {
    secret: "",
    algorithm: "SHA1",
    digits: 6,
    period: 30,
    issuer: ""
  };

  if (input.indexOf('secret=') !== -1) {
    const queryParams = input.match(/[?&]([^=]+)=([^&]*)/g);

    if (queryParams) {
      queryParams.forEach(param => {
        const keyValue = param.slice(1).split('=');
        const key = keyValue[0];
        const value = decodeURIComponent(keyValue[1]);

        if (key === 'secret') {
          params.secret = value;
        } else if (key === 'issuer') {
          params.issuer = value;
        } else if (key === 'algorithm') {
          params.algorithm = value;
        } else if (key === 'digits') {
          params.digits = parseInt(value);
        } else if (key === 'period') {
          params.period = parseInt(value);
        }
      });
    }
  } else {
    params.secret = input.replace(/\s+/g, '');
  }

  return params;
}


// 参数对象 → Uint8Array：用于加密/存储时的字节化
export function SecretParamsToUint8Array(params: ISecretParams): Uint8Array {
  const jsonString = JSON.stringify(params);
  const encoder = new util.TextEncoder();
  return encoder.encodeInto(jsonString);
}

// Uint8Array → 参数对象：从字节还原
export function Uint8ArrayToSecretParams(data: Uint8Array): ISecretParams {
  const decoder = new util.TextDecoder();
  const jsonString = decoder.decodeToString(data);
  return JSON.parse(jsonString) as ISecretParams;
}
