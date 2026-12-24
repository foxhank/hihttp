import { HiBodyText } from '../util/HiBodyText';
import { HiMediaType } from '../headers/HiMediaType';

export class HiCredentials {
  static basic(username: string, password: string, charset: string = 'ISO-8859-1'): string {
    const credential: string = username + ':' + password;
    const type: HiMediaType = HiMediaType.TEXT_PLAIN.withCharset(charset);
    const bytes: Uint8Array = HiBodyText.encode(type, credential);
    return 'Basic ' + HiCredentials.base64Encode(bytes);
  }

  // RFC 4648 base64（纯 ArkTS 实现，避免 util.Base64Helper 在不同运行时的行为差异）
  private static base64Encode(data: Uint8Array): string {
    const alphabet: string = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
    let result: string = '';
    let i: number = 0;
    while (i < data.length) {
      const b0: number = data[i];
      const has1: boolean = i + 1 < data.length;
      const has2: boolean = i + 2 < data.length;
      const b1: number = has1 ? data[i + 1] : 0;
      const b2: number = has2 ? data[i + 2] : 0;
      result += alphabet[(b0 >> 2) & 0x3F];
      result += alphabet[((b0 & 0x03) << 4) | ((b1 >> 4) & 0x0F)];
      result += has1 ? alphabet[((b1 & 0x0F) << 2) | ((b2 >> 6) & 0x03)] : '=';
      result += has2 ? alphabet[b2 & 0x3F] : '=';
      i += 3;
    }
    return result;
  }
}
