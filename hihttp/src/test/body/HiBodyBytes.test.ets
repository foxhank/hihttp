import { describe, it, expect } from '@ohos/hypium';
import { HiRequestBody } from '../../main/ets/hihttp/request/HiRequestBody';
import { HiResponseBody } from '../../main/ets/hihttp/response/HiResponseBody';
import { HiFormBodyBuilder } from '../../main/ets/hihttp/request/HiFormBodyBuilder';
import { HiFormBody } from '../../main/ets/hihttp/request/HiFormBody';
import { HiMultipartBodyBuilder } from '../../main/ets/hihttp/request/HiMultipartBodyBuilder';
import { HiMultipartBody } from '../../main/ets/hihttp/request/HiMultipartBody';
import { HiMediaType } from '../../main/ets/hihttp/headers/HiMediaType';
import { HiUrlCodec } from '../../main/ets/hihttp/url/HiUrlCodec';
import { HiRequest } from '../../main/ets/hihttp/request/HiRequest';
import { HiUrl } from '../../main/ets/hihttp/url/HiUrl';

// 二进制探针：含 0x00、0xFF 等 UTF-8 非法序列字节，用于验证字节路径无损
function binaryProbe(): Uint8Array {
  const data: Uint8Array = new Uint8Array(8);
  data[0] = 0x00;
  data[1] = 0x89;
  data[2] = 0x50;
  data[3] = 0xFF;
  data[4] = 0xFE;
  data[5] = 0x80;
  data[6] = 0x01;
  data[7] = 0x7F;
  return data;
}

function bytesEqual(a: Uint8Array, b: Uint8Array): boolean {
  if (a.length !== b.length) {
    return false;
  }
  for (let i: number = 0; i < a.length; i++) {
    if (a[i] !== b[i]) {
      return false;
    }
  }
  return true;
}

export default function hiBodyBytesTest() {
  describe('HiRequestBody bytes', () => {
    it('latin1_encoding_and_bom_precedence', 0, () => {
      const latin = HiMediaType.get('text/plain; charset=ISO-8859-1');
      expect(HiRequestBody.create(latin, 'é').bytes()[0]).assertEqual(233);
      const data = new Uint8Array([255, 254, 65, 0]);
      const response = HiResponseBody.createFromBytes(latin, data);
      data[2] = 66;
      expect(response.string()).assertEqual('A');
    });
    it('create_from_bytes_preserves_binary', 0, () => {
      const probe: Uint8Array = binaryProbe();
      const body: HiRequestBody = HiRequestBody.create(HiMediaType.OCTET_STREAM, probe);
      expect(bytesEqual(body.bytes(), probe)).assertTrue();
      expect(body.contentLength).assertEqual(probe.length);
    });

    it('create_from_string_utf8', 0, () => {
      const body: HiRequestBody = HiRequestBody.create(HiMediaType.TEXT_PLAIN, 'hello');
      expect(body.content).assertEqual('hello');
      expect(body.contentLength).assertEqual(5);
    });

    it('create_from_string_utf8_multibyte_length_is_bytes', 0, () => {
      const body: HiRequestBody = HiRequestBody.create(HiMediaType.TEXT_PLAIN, '你');
      expect(body.content).assertEqual('你');
      expect(body.contentLength).assertEqual(3);
    });
  });

  describe('HiResponseBody bytes', () => {
    it('createFromBytes_preserves_binary', 0, () => {
      const probe: Uint8Array = binaryProbe();
      const body: HiResponseBody = HiResponseBody.createFromBytes(HiMediaType.OCTET_STREAM, probe);
      expect(bytesEqual(body.bytes(), probe)).assertTrue();
      expect(body.contentLength()).assertEqual(probe.length);
    });

    it('string_roundtrip_multibyte', 0, () => {
      const body: HiResponseBody = HiResponseBody.create(HiMediaType.TEXT_PLAIN, '你好');
      expect(body.string()).assertEqual('你好');
      expect(body.contentLength()).assertEqual(6);
      expect(body.string()).assertEqual('');
      let mismatch: boolean = false;
      try { body.bytes(); } catch { mismatch = true; }
      expect(mismatch).assertTrue();
    });

    it('toHexString_hex_of_binary', 0, () => {
      const data: Uint8Array = new Uint8Array(2);
      data[0] = 0xDE;
      data[1] = 0xAD;
      const body: HiResponseBody = HiResponseBody.createFromBytes(undefined, data);
      expect(body.toHexString()).assertEqual('dead');
    });

    it('binary_without_utf8_corruption', 0, () => {
      const probe: Uint8Array = binaryProbe();
      const body: HiResponseBody = HiResponseBody.createFromBytes(undefined, probe);
      const bytes: Uint8Array = body.bytes();
      expect(bytes.length).assertEqual(8);
      expect(bytes[0]).assertEqual(0);
      expect(bytes[3]).assertEqual(0xFF);
    });
  });

  describe('HiFormBody bytes', () => {
    it('encodes_reserved_chars_and_utf8', 0, () => {
      const body: HiFormBody = new HiFormBodyBuilder()
        .add('key', 'a=b&c+d e')
        .build();
      expect(body.encodedValue(0)).assertEqual('a%3Db%26c%2Bd+e');
      const decoded: string = body.value(0);
      expect(decoded).assertEqual('a=b&c+d e');
    });

    it('utf8_value_byte_length', 0, () => {
      const body: HiFormBody = new HiFormBodyBuilder()
        .add('q', '你')
        .build();
      expect(body.encodedValue(0)).assertEqual('%E4%BD%A0');
      expect(body.bytes().length).assertEqual('q=%E4%BD%A0'.length);
    });
  });

  describe('HiMultipartBody bytes', () => {
    it('binary_part_preserved_through_concat', 0, () => {
      const probe: Uint8Array = binaryProbe();
      const binaryPart: HiRequestBody = HiRequestBody.create(HiMediaType.OCTET_STREAM, probe);
      const body: HiMultipartBody = new HiMultipartBodyBuilder()
        .addFormData('text', 'hello')
        .addFormDataWithFile('file', 'blob.bin', binaryPart)
        .build();
      const content: string = HiUrlCodec.utf8BytesToString(body.bytes());
      expect(content.indexOf('--' + body.boundary) === 0).assertTrue();
      expect(content.indexOf('name="text"') !== -1).assertTrue();
      expect(content.indexOf('filename="blob.bin"') !== -1).assertTrue();
      expect(content.indexOf('name="file"') !== -1).assertTrue();
      expect(content.endsWith('--' + body.boundary + '--\r\n')).assertTrue();
    });
  });

  describe('HiRequestBody binary in request', () => {
    it('toCurl_binary_body_approximate', 0, () => {
      const probe: Uint8Array = binaryProbe();
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/upload'))
        .post(HiRequestBody.create(HiMediaType.OCTET_STREAM, probe))
        .build();
      const curl: string = req.toCurl();
      expect(curl.indexOf('--data-binary @-') !== -1).assertTrue();
      expect(curl.indexOf('binary (8 bytes)') !== -1).assertTrue();
    });

    it('toCurl_text_body_inline', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/api'))
        .post(HiRequestBody.create(HiMediaType.TEXT_PLAIN, 'plain text'))
        .build();
      const curl: string = req.toCurl();
      expect(curl.indexOf("--data 'plain text'") !== -1).assertTrue();
    });
  });
}
