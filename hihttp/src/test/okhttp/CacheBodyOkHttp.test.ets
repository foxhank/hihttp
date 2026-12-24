// 移植自 OkHttp CacheControlTest.kt / FormBodyTest.kt / MultipartBodyTest.kt / ResponseBodyTest.kt：
// 沿用原测试名与期望值。
// 偏差说明：HiHeaders 存储时对头名称做小写规范化，multipart 渲染中的头名为小写（HTTP 语义等价）。
import { describe, it, expect } from '@ohos/hypium';
import { HiCacheControl, HiCacheControlBuilder } from '../../main/ets/hihttp/cache/HiCacheControl';
import { HiFormBodyBuilder } from '../../main/ets/hihttp/request/HiFormBodyBuilder';
import { HiFormBody } from '../../main/ets/hihttp/request/HiFormBody';
import { HiMultipartBodyBuilder } from '../../main/ets/hihttp/request/HiMultipartBodyBuilder';
import { HiMultipartBody } from '../../main/ets/hihttp/request/HiMultipartBody';
import { HiMultipartReader } from '../../main/ets/hihttp/request/HiMultipartReader';
import { HiRequestBody } from '../../main/ets/hihttp/request/HiRequestBody';
import { HiResponseBody } from '../../main/ets/hihttp/response/HiResponseBody';
import { HiMediaType } from '../../main/ets/hihttp/headers/HiMediaType';
import { HiUrlCodec } from '../../main/ets/hihttp/url/HiUrlCodec';

export default function cacheBodyOkHttpTest() {
  describe('CacheControl (ported from OkHttp CacheControlTest)', () => {
    it('parseEmpty', 0, () => {
      const cacheControl: HiCacheControl = HiCacheControl.parse('');
      expect(cacheControl.noCache).assertFalse();
      expect(cacheControl.noStore).assertFalse();
      expect(cacheControl.maxAgeSeconds).assertEqual(-1);
    });

    it('parseNoCache', 0, () => {
      const cacheControl: HiCacheControl = HiCacheControl.parse('no-cache');
      expect(cacheControl.noCache).assertTrue();
    });

    it('parseNoStore', 0, () => {
      const cacheControl: HiCacheControl = HiCacheControl.parse('no-store');
      expect(cacheControl.noStore).assertTrue();
    });

    it('parseMaxAge', 0, () => {
      const cacheControl: HiCacheControl = HiCacheControl.parse('max-age=60');
      expect(cacheControl.maxAgeSeconds).assertEqual(60);
    });

    it('parseMultipleDirectives', 0, () => {
      const cacheControl: HiCacheControl = HiCacheControl.parse('no-cache, no-store, max-age=60');
      expect(cacheControl.noCache).assertTrue();
      expect(cacheControl.noStore).assertTrue();
      expect(cacheControl.maxAgeSeconds).assertEqual(60);
    });

    it('forceNetworkToString', 0, () => {
      expect(HiCacheControl.FORCE_NETWORK.toString()).assertEqual('no-cache');
    });

    it('forceCacheToString', 0, () => {
      expect(HiCacheControl.FORCE_CACHE.toString()).assertEqual('max-stale=2147483647, only-if-cached');
    });

    it('buildNoCacheToString', 0, () => {
      const cacheControl: HiCacheControl = new HiCacheControlBuilder().noCache(true).build();
      expect(cacheControl.toString()).assertEqual('no-cache');
    });
  });

  describe('FormBody (ported from OkHttp FormBodyTest)', () => {
    it('formBodyCanEncodeSpaceEqualsAndAmpersand', 0, () => {
      const formBody: HiFormBody = new HiFormBodyBuilder()
        .add('a', 'b c=d&e')
        .build();
      expect(formBody.encodedValue(0)).assertEqual('b+c%3Dd%26e');
    });

    it('formBodyUsesPlusForSpace', 0, () => {
      const formBody: HiFormBody = new HiFormBodyBuilder()
        .add('a b', 'c d')
        .build();
      expect(formBody.encodedName(0)).assertEqual('a+b');
      expect(formBody.encodedValue(0)).assertEqual('c+d');
    });

    it('formContentType', 0, () => {
      const formBody: HiFormBody = new HiFormBodyBuilder().add('a', 'b').build();
      expect(formBody.contentType()).assertEqual('application/x-www-form-urlencoded');
    });

    it('formContentLengthIsByteCount', 0, () => {
      const formBody: HiFormBody = new HiFormBodyBuilder().add('q', '你').build();
      // "q=%E4%BD%A0" 共 11 个 ASCII 字符即 11 字节
      expect(formBody.contentLength).assertEqual(11);
    });

    it('formRoundTrip', 0, () => {
      const formBody: HiFormBody = new HiFormBodyBuilder()
        .add('name', 'alice')
        .addEncoded('raw', 'a%20b')
        .build();
      expect(formBody.size()).assertEqual(2);
      expect(formBody.name(0)).assertEqual('name');
      expect(formBody.value(0)).assertEqual('alice');
      expect(formBody.encodedValue(1)).assertEqual('a%20b');
      expect(formBody.value(1)).assertEqual('a b');
    });
  });

  describe('MultipartBody (ported from OkHttp MultipartBodyTest)', () => {
    it('basicRendering', 0, () => {
      const body: HiMultipartBody = new HiMultipartBodyBuilder()
        .setBoundary('AaB03x')
        .addFormData('simple', 'OkHttp')
        .build();
      const expected: string = '--AaB03x\r\n'
        + 'Content-Disposition: form-data; name="simple"\r\n'
        + '\r\n'
        + 'OkHttp\r\n'
        + '--AaB03x--\r\n';
      expect(HiUrlCodec.utf8BytesToString(body.bytes())).assertEqual(expected);
    });

    it('renderingWithFilePart', 0, () => {
      const fileBody: HiRequestBody = HiRequestBody.create(HiMediaType.OCTET_STREAM, 'BINARY');
      const body: HiMultipartBody = new HiMultipartBodyBuilder()
        .setBoundary('AaB03x')
        .addFormDataWithFile('file', 'data.bin', fileBody)
        .build();
      const rendered: string = HiUrlCodec.utf8BytesToString(body.bytes());
      expect(rendered.indexOf('filename="data.bin"') !== -1).assertTrue();
      expect(rendered.indexOf('BINARY') !== -1).assertTrue();
      expect(rendered.endsWith('--AaB03x--\r\n')).assertTrue();
    });

    it('contentTypeIncludesBoundary', 0, () => {
      const body: HiMultipartBody = new HiMultipartBodyBuilder()
        .setBoundary('AaB03x')
        .addFormData('a', 'b')
        .build();
      expect(body.contentType()).assertEqual('multipart/mixed; boundary=AaB03x');
    });

    it('readerRoundTripsBinaryPart', 0, () => {
      const data: Uint8Array = new Uint8Array(4);
      data[0] = 0x00;
      data[1] = 0xFF;
      data[2] = 0x89;
      data[3] = 0x50;
      const rendered: HiMultipartBody = new HiMultipartBodyBuilder()
        .setBoundary('AaB03x')
        .addFormData('text', 'hello')
        .addFormDataWithFile('file', 'blob.bin', HiRequestBody.create(HiMediaType.OCTET_STREAM, data))
        .build();
      const reader: HiMultipartReader = new HiMultipartReader('AaB03x', rendered.bytes());
      const part1 = reader.nextPart();
      expect(part1 !== undefined).assertTrue();
      if (part1 !== undefined) {
        expect(part1.body.content).assertEqual('hello');
      }
      const part2 = reader.nextPart();
      expect(part2 !== undefined).assertTrue();
      if (part2 !== undefined) {
        const bytes: Uint8Array = part2.body.bytes();
        expect(bytes.length).assertEqual(4);
        expect(bytes[0]).assertEqual(0);
        expect(bytes[1]).assertEqual(0xFF);
        expect(bytes[2]).assertEqual(0x89);
        expect(bytes[3]).assertEqual(0x50);
      }
      expect(reader.nextPart() === undefined).assertTrue();
    });
  });

  describe('ResponseBody (ported from OkHttp ResponseBodyTest)', () => {
    it('stringUtf8', 0, () => {
      const body: HiResponseBody = HiResponseBody.create(HiMediaType.TEXT_PLAIN, 'OkHttp');
      expect(body.string()).assertEqual('OkHttp');
    });

    it('byteLengthIsUtf8Bytes', 0, () => {
      const body: HiResponseBody = HiResponseBody.create(HiMediaType.TEXT_PLAIN, '你');
      expect(body.contentLength()).assertEqual(3);
    });

    it('bytesRoundTripBinary', 0, () => {
      const data: Uint8Array = new Uint8Array(3);
      data[0] = 0x00;
      data[1] = 0x7F;
      data[2] = 0xFF;
      const body: HiResponseBody = HiResponseBody.createFromBytes(undefined, data);
      const out: Uint8Array = body.bytes();
      expect(out.length).assertEqual(3);
      expect(out[2]).assertEqual(0xFF);
    });

    it('toHexStringHex', 0, () => {
      const body: HiResponseBody = HiResponseBody.create(HiMediaType.TEXT_PLAIN, 'A');
      expect(body.toHexString()).assertEqual('41');
    });
  });
}
