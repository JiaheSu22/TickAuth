/*
  文件说明：
  HMAC 计算封装。基于 CryptoFramework 创建 MAC，并以字节密钥+消息进行计算，
  返回最终的校验字节序列。供 TOTP 等上层算法调用。
  使用组件：@kit.CryptoArchitectureKit（Mac/HMAC）、hilog 日志。
  生命周期：纯异步方法，无 UI 生命周期。
*/

import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { Constants } from '../common/Constants';

const TAG: string = "GenerateHMAC"

// 基于原始字节构造 HMAC 对称密钥：用于后续 Mac 初始化
async function generateSymKeyByData(symKeyData: Uint8Array) {
  let symKeyBlob: cryptoFramework.DataBlob = { data: symKeyData };
  let aesGenerator = cryptoFramework.createSymKeyGenerator('HMAC');
  let symKey = await aesGenerator.convertKey(symKeyBlob);
  hilog.info(Constants.DOMAIN, TAG, "GenerateSymKey Succeed")

  return symKey;
}

// 计算 HMAC：
// - secret: 原始密钥字节
// - message: 需计算的消息（计数器）
// - macAlgName: 算法名称（如 "SHA1"/"SHA256"/"SHA512"）
export async function GenerateHMAC(secret: Uint8Array, message: Uint8Array, macAlgName: string): Promise<Uint8Array> {
  hilog.info(Constants.DOMAIN, TAG, "GenerateHMAC Start")

  let key = await generateSymKeyByData(secret);
  hilog.debug(Constants.DOMAIN, TAG, "GenerateSymKey Succeed")

  // 创建并初始化 Mac 实例
  let mac = cryptoFramework.createMac(macAlgName);
  await mac.init(key);
  hilog.debug(Constants.DOMAIN, TAG, "Mac Init Succeed")
  await mac.update({ data: message });
  hilog.debug(Constants.DOMAIN, TAG, "Mac Crypto Succeed")
  let macResult = await mac.doFinal();
  hilog.info(Constants.DOMAIN, TAG, "GenerateHMAC Succeed")

  return macResult.data;
}