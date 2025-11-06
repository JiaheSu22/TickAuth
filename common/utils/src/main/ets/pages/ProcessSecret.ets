import { JSON, util } from "@kit.ArkTS"

// Consider using @ohos.url
export interface ISecretParams {
  secret: string;
  algorithm: string;
  digits: number;
  period: number;
  issuer: string;
}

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


export function SecretParamsToUint8Array(params: ISecretParams): Uint8Array {
  const jsonString = JSON.stringify(params);
  const encoder = new util.TextEncoder();
  return encoder.encodeInto(jsonString);
}

export function Uint8ArrayToSecretParams(data: Uint8Array): ISecretParams {
  const decoder = new util.TextDecoder();
  const jsonString = decoder.decodeToString(data);
  return JSON.parse(jsonString) as ISecretParams;
}
