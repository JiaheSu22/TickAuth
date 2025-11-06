import { scanBarcode, scanCore } from "@kit.ScanKit";
import { Logger } from "./Logger";
import { ProcessSecret, ISecretParams } from "./ProcessSecret"
import { Constants } from "../common/Constants"
import { hilog } from "@kit.PerformanceAnalysisKit";

const logger = new Logger(getContext(this))
const TAG: string = "CatchSecretByScan"

interface IScanParam {
  raw: string;
  SecretParams: ISecretParams;
}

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
