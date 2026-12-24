import { describe, it, expect } from '@ohos/hypium';
import { HiRequest } from '../../main/ets/hihttp/request/HiRequest';
import { HiRequestBuilder } from '../../main/ets/hihttp/request/HiRequest';
import { HiRequestBody } from '../../main/ets/hihttp/request/HiRequestBody';
import { HiFormBody } from '../../main/ets/hihttp/request/HiFormBody';
import { HiFormBodyBuilder } from '../../main/ets/hihttp/request/HiFormBodyBuilder';
import { HiMultipartBody } from '../../main/ets/hihttp/request/HiMultipartBody';
import { HiMultipartBodyBuilder } from '../../main/ets/hihttp/request/HiMultipartBodyBuilder';
import { HiMultipartPart } from '../../main/ets/hihttp/request/HiMultipartBody';
import { HiMediaType } from '../../main/ets/hihttp/headers/HiMediaType';
import { HiHeaders } from '../../main/ets/hihttp/headers/HiHeaders';
import { HiUrl } from '../../main/ets/hihttp/url/HiUrl';
import { HiUrlCodec } from '../../main/ets/hihttp/url/HiUrlCodec';
import { HiCacheControl } from '../../main/ets/hihttp/cache/HiCacheControl';

export default function hiRequestTest() {
  describe('HiRequest', () => {
    it('builder_basic', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/path'))
        .build();
      expect(req.method).assertEqual('GET');
      expect(req.url.host).assertEqual('example.com');
    });

    it('builder_post', 0, () => {
      const body: HiRequestBody = HiRequestBody.create(HiMediaType.APPLICATION_JSON, '{"key":"value"}');
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/api'))
        .post(body)
        .build();
      expect(req.method).assertEqual('POST');
      expect(req.body !== undefined).assertTrue();
    });

    it('builder_urlString', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .urlString('https://example.com/test')
        .build();
      expect(req.url.host).assertEqual('example.com');
    });

    it('builder_addHeader', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .addHeader('Accept', 'application/json')
        .build();
      expect(req.header('Accept')).assertEqual('application/json');
    });

    it('builder_header_overwrite', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .addHeader('X-Custom', 'old')
        .header('X-Custom', 'new')
        .build();
      expect(req.header('X-Custom')).assertEqual('new');
    });

    it('builder_removeHeader', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .addHeader('X-Custom', 'val')
        .removeHeader('X-Custom')
        .build();
      expect(req.header('X-Custom')).assertEqual(undefined);
    });

    it('builder_noUrl_throws', 0, () => {
      let threw: boolean = false;
      try {
        HiRequest.builder().build();
      } catch (e) {
        threw = true;
      }
      expect(threw).assertTrue();
    });

    it('newBuilder_roundtrip', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .addHeader('Accept', 'text/html')
        .build();
      const req2: HiRequest = req.newBuilder().build();
      expect(req2.header('Accept')).assertEqual('text/html');
    });

    it('isHttps', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      expect(req.isHttps()).assertTrue();
    });

    it('isNotHttps', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('http://example.com/'))
        .build();
      expect(req.isHttps()).assertFalse();
    });

    it('toString', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/api'))
        .build();
      expect(req.toString()).assertEqual('GET https://example.com/api');
    });

    it('cacheControl_noCache', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .addHeader('Cache-Control', 'no-cache')
        .build();
      const cc: HiCacheControl = req.cacheControl;
      expect(cc.noCache).assertTrue();
    });

    it('cacheControl_maxAge', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .addHeader('Cache-Control', 'max-age=60')
        .build();
      const cc: HiCacheControl = req.cacheControl;
      expect(cc.maxAgeSeconds).assertEqual(60);
    });

    it('cacheControl_lazy_cached', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .addHeader('Cache-Control', 'no-store')
        .build();
      const cc1: HiCacheControl = req.cacheControl;
      const cc2: HiCacheControl = req.cacheControl;
      expect(cc1.noStore).assertTrue();
      expect(cc2.noStore).assertTrue();
    });

    it('toCurl_get', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/api'))
        .addHeader('Accept', 'application/json')
        .build();
      const curl: string = req.toCurl();
      expect(curl.indexOf('curl') === 0).assertTrue();
      expect(curl.indexOf('https://example.com/api') !== -1).assertTrue();
      expect(curl.indexOf('-H') !== -1).assertTrue();
    });

    it('toCurl_post_withBody', 0, () => {
      const body: HiRequestBody = HiRequestBody.create(HiMediaType.APPLICATION_JSON, '{"key":"value"}');
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/api'))
        .post(body)
        .build();
      const curl: string = req.toCurl();
      expect(curl.indexOf('--data') !== -1).assertTrue();
    });

    it('toCurl_noBody', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/api'))
        .build();
      const curl: string = req.toCurl(false);
      expect(curl.indexOf('--data') === -1).assertTrue();
    });

    it('builder_cacheControl', 0, () => {
      const cc: HiCacheControl = new HiCacheControl(true, false, -1, -1, -1, false, false, false, false, -1, false, false);
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .cacheControl(cc)
        .build();
      expect(req.header('Cache-Control')).assertEqual('no-cache');
    });

    it('builder_cacheControl_empty_removesHeader', 0, () => {
      const cc: HiCacheControl = new HiCacheControl(false, false, -1, -1, -1, false, false, false, false, -1, false, false);
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .addHeader('Cache-Control', 'no-cache')
        .cacheControl(cc)
        .build();
      expect(req.header('Cache-Control')).assertEqual(undefined);
    });

    it('headersForName_multiValue', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .addHeader('Accept', 'text/html')
        .addHeader('Accept', 'application/json')
        .build();
      const values: string[] = req.headersForName('Accept');
      expect(values.length).assertEqual(2);
      expect(values[0]).assertEqual('text/html');
      expect(values[1]).assertEqual('application/json');
    });

    it('cacheUrlOverride_default_empty', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      expect(req.cacheUrlOverride).assertEqual('');
    });

    it('cacheUrlOverride_set', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .cacheUrlOverride('https://cdn.example.com/resource')
        .build();
      expect(req.cacheUrlOverride).assertEqual('https://cdn.example.com/resource');
    });

    it('gzip_encodes_request_body', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .post(HiRequestBody.createEmpty())
        .gzip()
        .build();
      expect(req.header('Content-Encoding')).assertEqual('gzip');
    });
  });

  describe('HiRequestBody', () => {
    it('create', 0, () => {
      const body: HiRequestBody = HiRequestBody.create(HiMediaType.TEXT_PLAIN, 'hello');
      expect(body.content).assertEqual('hello');
      expect(body.contentLength).assertEqual(5);
    });

    it('createEmpty', 0, () => {
      const body: HiRequestBody = HiRequestBody.createEmpty();
      expect(body.content).assertEqual('');
      expect(body.contentLength).assertEqual(0);
    });

    it('contentType', 0, () => {
      const body: HiRequestBody = HiRequestBody.create(HiMediaType.APPLICATION_JSON, '{}');
      expect(body.contentType().indexOf('application/json') !== -1).assertTrue();
    });
  });

  describe('HiFormBody', () => {
    it('builder_basic', 0, () => {
      const body: HiFormBody = new HiFormBodyBuilder()
        .add('name', 'alice')
        .add('age', '30')
        .build();
      expect(body.size()).assertEqual(2);
      expect(body.name(0)).assertEqual('name');
      expect(body.value(0)).assertEqual('alice');
    });

    it('builder_encodes', 0, () => {
      const body: HiFormBody = new HiFormBodyBuilder()
        .add('a b', 'c=d')
        .build();
      expect(body.encodedName(0).indexOf(' ') === -1).assertTrue();
      expect(body.encodedValue(0).indexOf('=') === -1).assertTrue();
    });

    it('contentType', 0, () => {
      const body: HiFormBody = new HiFormBodyBuilder()
        .add('a', 'b')
        .build();
      expect(body.contentType().indexOf('application/x-www-form-urlencoded') !== -1).assertTrue();
    });

    it('writeTo', 0, () => {
      const body: HiFormBody = new HiFormBodyBuilder()
        .add('name', 'alice')
        .add('age', '30')
        .build();
      const written: Uint8Array = body.writeTo();
      expect(HiUrlCodec.utf8BytesToString(written)).assertEqual(body.content);
      expect(body.content.indexOf('name') !== -1).assertTrue();
    });
  });

  describe('HiMultipartPart', () => {
    it('static_create', 0, () => {
      const headers: HiHeaders = HiHeaders.of(['Content-Disposition', 'form-data; name="field"']);
      const body: HiRequestBody = HiRequestBody.create(HiMediaType.TEXT_PLAIN, 'val');
      const part: HiMultipartPart = HiMultipartPart.create(headers, body);
      expect(part.body.content).assertEqual('val');
    });

    it('static_createFormData', 0, () => {
      const part: HiMultipartPart = HiMultipartPart.createFormData('username', 'alice');
      expect(part.body.content).assertEqual('alice');
      expect(part.headers.get('Content-Disposition') !== undefined).assertTrue();
    });

    it('static_createFormDataWithFile', 0, () => {
      const body: HiRequestBody = HiRequestBody.create(HiMediaType.OCTET_STREAM, 'filedata');
      const part: HiMultipartPart = HiMultipartPart.createFormDataWithFile('upload', 'test.txt', body);
      expect(part.body.content).assertEqual('filedata');
      const disp: string | undefined = part.headers.get('Content-Disposition');
      expect(disp !== undefined).assertTrue();
      if (disp !== undefined) {
        expect(disp.indexOf('filename') !== -1).assertTrue();
      }
    });
  });

  describe('HiMultipartBody', () => {
    it('builder_addFormData', 0, () => {
      const body: HiMultipartBody = new HiMultipartBodyBuilder()
        .addFormData('field1', 'value1')
        .addFormData('field2', 'value2')
        .build();
      expect(body.size()).assertEqual(2);
    });

    it('builder_contentType', 0, () => {
      const body: HiMultipartBody = new HiMultipartBodyBuilder()
        .addFormData('a', 'b')
        .build();
      expect(body.contentType().indexOf('multipart/mixed') !== -1).assertTrue();
    });

    it('builder_boundary', 0, () => {
      const body: HiMultipartBody = new HiMultipartBodyBuilder()
        .addFormData('a', 'b')
        .build();
      expect(body.boundary.length > 0).assertTrue();
    });

    it('static_mediaTypes', 0, () => {
      expect(HiMultipartBody.MIXED.mediaType).assertEqual('multipart/mixed');
      expect(HiMultipartBody.FORM.mediaType).assertEqual('multipart/form-data');
    });

    it('get_with_body_throws', 0, () => {
      let threw: boolean = false;
      try {
        HiRequest.builder()
          .url(HiUrl.parse('https://example.com/'))
          .method('GET', HiRequestBody.create(HiMediaType.TEXT_PLAIN, 'x'));
      } catch (e) {
        threw = true;
      }
      expect(threw).assertTrue();
    });

    it('head_with_body_throws', 0, () => {
      let threw: boolean = false;
      try {
        HiRequest.builder()
          .url(HiUrl.parse('https://example.com/'))
          .method('HEAD', HiRequestBody.createEmpty());
      } catch (e) {
        threw = true;
      }
      expect(threw).assertTrue();
    });

    it('multipart_disposition_escapes_quotes', 0, () => {
      const body: HiMultipartBody = new HiMultipartBodyBuilder()
        .addFormDataWithFile('f', 'a"b.txt', HiRequestBody.create(HiMediaType.OCTET_STREAM, 'x'))
        .build();
      const first: HiMultipartPart = body.part(0);
      const disposition: string = first.headers.get('Content-Disposition') as string;
      expect(disposition.indexOf('a%22b.txt') !== -1).assertTrue();
    });
  });
}
