import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { Constants } from '../common/Constants';

const TAG: string = "GenerateHMAC"

async function generateSymKeyByData(symKeyData: Uint8Array) {
  let symKeyBlob: cryptoFramework.DataBlob = { data: symKeyData };
  let aesGenerator = cryptoFramework.createSymKeyGenerator('HMAC');
  let symKey = await aesGenerator.convertKey(symKeyBlob);
  hilog.info(Constants.DOMAIN, TAG, "GenerateSymKey Succeed")

  return symKey;
}

export async function GenerateHMAC(secret: Uint8Array, message: Uint8Array, macAlgName: string): Promise<Uint8Array> {
  hilog.info(Constants.DOMAIN, TAG, "GenerateHMAC Start")

  let key = await generateSymKeyByData(secret);
  hilog.debug(Constants.DOMAIN, TAG, "GenerateSymKey Succeed")

  let mac = cryptoFramework.createMac(macAlgName);
  await mac.init(key);
  hilog.debug(Constants.DOMAIN, TAG, "Mac Init Succeed")
  await mac.update({ data: message });
  hilog.debug(Constants.DOMAIN, TAG, "Mac Crypto Succeed")
  let macResult = await mac.doFinal();
  hilog.info(Constants.DOMAIN, TAG, "GenerateHMAC Succeed")

  return macResult.data;
}