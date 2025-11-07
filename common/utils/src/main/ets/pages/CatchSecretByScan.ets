/*
  文件说明：
  扫码解析工具。调用 ScanKit 打开扫码界面，读取二维码/条形码原始内容，
  并将 otpauth URL 或原始密钥解析为结构化参数，返回给上层用于新增密钥。
  使用组件：@kit.ScanKit、hilog 日志、自定义 Logger、ProcessSecret。
  生命周期：纯方法工具，无 UI 生命周期；异常向上抛出由调用方处理。
*/

import { scanBarcode, scanCore } from "@kit.ScanKit";
import { Logger } from "./Logger";
import { ProcessSecret, ISecretParams } from "./ProcessSecret"
import { Constants } from "../common/Constants"
import { hilog } from "@kit.PerformanceAnalysisKit";

const logger = new Logger(getContext(this))
const TAG: string = "CatchSecretByScan"

// 扫码结果结构：raw 为原始字符串，SecretParams 为解析后的 otpauth 参数
interface IScanParam {
  raw: string;
  SecretParams: ISecretParams;
}

// 拉起扫码能力并解析 otpauth 参数：
// - 依赖 ScanKit，允许相册、支持多种码型
// - 返回原始文本与结构化参数，供上层写入/编辑
export async function CatchSecretByScan(context: Context): Promise<IScanParam> {
  hilog.info(Constants.DOMAIN, TAG, "CatchSecretByScan Start")

  let options: scanBarcode.ScanOptions = {
    scanTypes: [scanCore.ScanType.ALL],
    enableMultiMode: true,
    enableAlbum: true
  };
  hilog.debug(Constants.DOMAIN, TAG, "ScanOption: %{public}s", String(options))

  try {
    const result: scanBarcode.ScanResult = await scanBarcode.startScanForResult(context, options);
    const params = ProcessSecret(result.originalValue);
    hilog.debug(Constants.DOMAIN, TAG,
      "ScanResult(hasProcess): issuer: %{public}s, secret: %{private}s, algorithm: %{public}s, digits: %{public}d, period: %{public}d, ",
      params.issuer, params.secret, params.algorithm, params.digits, params.period)

    logger.info(Constants.DOMAIN, TAG, "CatchSecretByScan Succeed")
    return { raw: result.originalValue, SecretParams: params };
  } catch (e) {
    logger.error(Constants.DOMAIN, TAG, "CatchSecretByScan Fatal: %{public}s", String(e))
    throw new Error(`CatchSecretByScan: ${e}`);
  }
}
