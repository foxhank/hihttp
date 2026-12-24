import { util } from '@kit.ArkTS';
import { HiMediaType } from '../headers/HiMediaType';
import { HiUrlCodec } from '../url/HiUrlCodec';

// Text factories only. Byte-array bodies must not be transcoded.
export class HiBodyText {
  static type(type: HiMediaType | undefined): HiMediaType | undefined {
    if (type === undefined) { return undefined; }
    const name: string = HiBodyText.charset(type);
    if (['utf8', 'iso88591', 'latin1', 'usascii', 'ascii', 'utf16', 'utf16le', 'utf16be'].indexOf(name) >= 0) {
      return type;
    }
    if (type.charset.length > 0) {
      try {
        util.TextEncoder.create(type.charset);
        return type;
      } catch { return HiMediaType.parse(type.toString() + '; charset=utf-8'); }
    }
    return HiMediaType.get(type.toString() + '; charset=utf-8');
  }

  private static charset(type: HiMediaType | undefined): string {
    return (type?.charset ?? '').toLowerCase().replace(/[-_]/g, '');
  }

  static encode(type: HiMediaType | undefined, text: string): Uint8Array {
    const charset: string = HiBodyText.charset(type);
    if (charset === '' || charset === 'utf8') { return HiUrlCodec.utf8BytesOf(text); }
    const bytes: number[] = [];
    if (charset === 'iso88591' || charset === 'latin1' || charset === 'usascii' || charset === 'ascii') {
      const limit: number = charset === 'usascii' || charset === 'ascii' ? 127 : 255;
      for (const ch of text) {
        const n: number = ch.charCodeAt(0);
        bytes.push(n <= limit ? n : 63);
      }
    } else if (charset === 'utf16le' || charset === 'utf16be' || charset === 'utf16') {
      if (charset === 'utf16' && text.length > 0) { bytes.push(254, 255); }
      for (let i: number = 0; i < text.length; i++) {
        const n: number = text.charCodeAt(i);
        if (charset === 'utf16le') { bytes.push(n & 255, n >> 8); } else { bytes.push(n >> 8, n & 255); }
      }
    } else {
      try { return util.TextEncoder.create(type?.charset).encodeInto(text); }
      catch { return HiUrlCodec.utf8BytesOf(text); }
    }
    return new Uint8Array(bytes);
  }

  static decode(type: HiMediaType | undefined, data: Uint8Array): string {
    let charset: string = HiBodyText.charset(type);
    let offset: number = 0;
    if (data[0] === 0 && data[1] === 0 && data[2] === 254 && data[3] === 255) {
      charset = 'utf32be'; offset = 4;
    } else if (data[0] === 255 && data[1] === 254 && data[2] === 0 && data[3] === 0) {
      charset = 'utf32le'; offset = 4;
    } else if (data[0] === 239 && data[1] === 187 && data[2] === 191) {
      charset = 'utf8'; offset = 3;
    } else if (data[0] === 255 && data[1] === 254) {
      charset = 'utf16le'; offset = 2;
    } else if (data[0] === 254 && data[1] === 255) {
      charset = 'utf16be'; offset = 2;
    }
    let result: string = '';
    if (charset === 'utf32be' || charset === 'utf32le') {
      const view: DataView = new DataView(data.buffer, data.byteOffset, data.byteLength);
      for (; offset + 3 < data.length; offset += 4) {
        const cp: number = view.getUint32(offset, charset === 'utf32le');
        result += String.fromCodePoint(cp <= 1114111 && !(cp >= 55296 && cp <= 57343) ? cp : 65533);
      }
      return offset < data.length ? result + '�' : result;
    }
    if (charset === 'utf16le' || charset === 'utf16be' || charset === 'utf16') {
      for (; offset + 1 < data.length; offset += 2) {
        const n: number = charset === 'utf16le' ? data[offset] | data[offset + 1] << 8 :
          data[offset] << 8 | data[offset + 1];
        result += String.fromCharCode(n);
      }
      return offset < data.length ? result + '�' : result;
    }
    if (charset === 'iso88591' || charset === 'latin1' || charset === 'usascii' || charset === 'ascii') {
      const ascii: boolean = charset === 'usascii' || charset === 'ascii';
      for (; offset < data.length; offset++) {
        result += String.fromCharCode(ascii && data[offset] > 127 ? 65533 : data[offset]);
      }
      return result;
    }
    if (charset !== '' && charset !== 'utf8') {
      try { return util.TextDecoder.create(type?.charset).decodeToString(data.subarray(offset)); }
      catch { return HiUrlCodec.utf8BytesToString(data.subarray(offset)); }
    }
    return HiUrlCodec.utf8BytesToString(data.subarray(offset));
  }
}
