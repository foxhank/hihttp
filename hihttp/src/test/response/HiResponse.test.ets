import { describe, it, expect } from '@ohos/hypium';
import { HiResponse } from '../../main/ets/hihttp/response/HiResponse';
import { HiResponseBuilder } from '../../main/ets/hihttp/response/HiResponse';
import { HiResponseBody } from '../../main/ets/hihttp/response/HiResponseBody';
import { HiRequest } from '../../main/ets/hihttp/request/HiRequest';
import { HiHeaders } from '../../main/ets/hihttp/headers/HiHeaders';
import { HiHeadersBuilder } from '../../main/ets/hihttp/headers/HiHeadersBuilder';
import { HiMediaType } from '../../main/ets/hihttp/headers/HiMediaType';
import { HiUrl } from '../../main/ets/hihttp/url/HiUrl';
import { HiProtocol } from '../../main/ets/hihttp/protocol/HiProtocol';

export default function hiResponseTest() {
  describe('HiResponse', () => {
    it('builder_basic', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const resp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1)
        .request(req)
        .code(200)
        .message('OK')
        .build();
      expect(resp.code).assertEqual(200);
      expect(resp.message).assertEqual('OK');
      expect(resp.protocol).assertEqual(HiProtocol.HTTP_1_1);
    });

    it('isSuccessful_2xx', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const resp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
        .request(req)
        .code(204)
        .build();
      expect(resp.isSuccessful()).assertTrue();
    });

    it('isSuccessful_3xx_not', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const resp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
        .request(req)
        .code(301)
        .build();
      expect(resp.isSuccessful()).assertFalse();
    });

    it('isRedirect_300', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const resp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
        .request(req)
        .code(300)
        .build();
      expect(resp.isRedirect()).assertTrue();
    });

    it('isRedirect_301', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const resp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
        .request(req)
        .code(301)
        .build();
      expect(resp.isRedirect()).assertTrue();
    });

    it('isRedirect_302', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const resp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
        .request(req)
        .code(302)
        .build();
      expect(resp.isRedirect()).assertTrue();
    });

    it('isRedirect_303', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const resp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
        .request(req)
        .code(303)
        .build();
      expect(resp.isRedirect()).assertTrue();
    });

    it('isRedirect_307', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const resp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
        .request(req)
        .code(307)
        .build();
      expect(resp.isRedirect()).assertTrue();
    });

    it('isRedirect_308', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const resp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
        .request(req)
        .code(308)
        .build();
      expect(resp.isRedirect()).assertTrue();
    });

    it('isRedirect_200_not', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const resp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
        .request(req)
        .code(200)
        .build();
      expect(resp.isRedirect()).assertFalse();
    });

    it('header', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const headers: HiHeaders = new HiHeadersBuilder()
        .add('Content-Type', 'text/html')
        .build();
      const resp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
        .request(req)
        .code(200)
        .headers(headers)
        .build();
      expect(resp.header('Content-Type')).assertEqual('text/html');
      expect(resp.header('Missing', 'default')).assertEqual('default');
    });

    it('networkResponse', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const networkResp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1)
        .request(req)
        .code(200)
        .message('OK')
        .build();
      const resp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
        .request(req)
        .code(200)
        .networkResponse(networkResp)
        .build();
      expect(resp.networkResponse !== undefined).assertTrue();
      if (resp.networkResponse !== undefined) {
        expect(resp.networkResponse.code).assertEqual(200);
      }
    });

    it('cacheResponse', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const cacheResp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
        .request(req)
        .code(200)
        .build();
      const resp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
        .request(req)
        .code(200)
        .cacheResponse(cacheResp)
        .build();
      expect(resp.cacheResponse !== undefined).assertTrue();
    });

    it('priorResponse', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const priorResp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
        .request(req)
        .code(302)
        .build();
      const resp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
        .request(req)
        .code(200)
        .priorResponse(priorResp)
        .build();
      expect(resp.priorResponse !== undefined).assertTrue();
      if (resp.priorResponse !== undefined) {
        expect(resp.priorResponse.code).assertEqual(302);
      }
    });

    it('networkResponse_undefined_byDefault', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const resp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
        .request(req)
        .code(200)
        .build();
      expect(resp.networkResponse).assertEqual(undefined);
      expect(resp.cacheResponse).assertEqual(undefined);
      expect(resp.priorResponse).assertEqual(undefined);
    });

    it('cacheControl_lazy', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const headers: HiHeaders = new HiHeadersBuilder()
        .add('Cache-Control', 'max-age=3600, public')
        .build();
      const resp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
        .request(req)
        .code(200)
        .headers(headers)
        .build();
      const cc = resp.cacheControl;
      expect(cc.maxAgeSeconds).assertEqual(3600);
      expect(cc.isPublic).assertTrue();
    });

    it('cacheControl_noHeader', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const resp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
        .request(req)
        .code(200)
        .build();
      const cc = resp.cacheControl;
      expect(cc.noCache).assertFalse();
      expect(cc.noStore).assertFalse();
    });

    it('challenges_401', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const headers: HiHeaders = new HiHeadersBuilder()
        .add('WWW-Authenticate', 'Basic realm="Access"')
        .build();
      const resp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
        .request(req)
        .code(401)
        .headers(headers)
        .build();
      const challenges = resp.challenges();
      expect(challenges.length).assertEqual(1);
      expect(challenges[0].scheme).assertEqual('Basic');
      expect(challenges[0].realm).assertEqual('Access');
    });

    it('challenges_407', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const headers: HiHeaders = new HiHeadersBuilder()
        .add('Proxy-Authenticate', 'Basic realm="Proxy"')
        .build();
      const resp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
        .request(req)
        .code(407)
        .headers(headers)
        .build();
      const challenges = resp.challenges();
      expect(challenges.length).assertEqual(1);
      expect(challenges[0].realm).assertEqual('Proxy');
    });

    it('challenges_200_empty', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const resp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
        .request(req)
        .code(200)
        .build();
      expect(resp.challenges().length).assertEqual(0);
    });

    it('newBuilder_roundtrip', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const resp: HiResponse = new HiResponseBuilder()
        .request(req)
        .code(200)
        .message('OK')
        .protocol(HiProtocol.HTTP_2)
        .sentRequestAtMillis(1000)
        .receivedResponseAtMillis(2000)
        .build();
      const resp2: HiResponse = resp.newBuilder().build();
      expect(resp2.code).assertEqual(200);
      expect(resp2.message).assertEqual('OK');
      expect(resp2.protocol).assertEqual(HiProtocol.HTTP_2);
      expect(resp2.sentRequestAtMillis).assertEqual(1000);
      expect(resp2.receivedResponseAtMillis).assertEqual(2000);
    });

    it('toString', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const resp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1)
        .request(req)
        .code(200)
        .message('OK')
        .build();
      expect(resp.toString()).assertEqual('HTTP/1.1 200 OK');
    });
  });

  describe('HiResponseBody', () => {
    it('create', 0, () => {
      const body: HiResponseBody = HiResponseBody.create(HiMediaType.TEXT_PLAIN, 'hello');
      expect(body.string()).assertEqual('hello');
      expect(body.contentLength()).assertEqual(5);
    });

    it('empty', 0, () => {
      const body: HiResponseBody = HiResponseBody.empty();
      expect(body.string()).assertEqual('');
      expect(body.contentLength()).assertEqual(0);
    });

    it('contentType', 0, () => {
      const body: HiResponseBody = HiResponseBody.create(HiMediaType.APPLICATION_JSON, '{}');
      const mt: HiMediaType | undefined = body.contentType();
      expect(mt !== undefined).assertTrue();
      if (mt !== undefined) {
        expect(mt.mediaType).assertEqual('application/json');
      }
    });

    it('protocol_is_enum', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const resp: HiResponse = new HiResponseBuilder().message('')
        .request(req)
        .code(200)
        .protocol(HiProtocol.HTTP_1_1)
        .build();
      expect(resp.protocol).assertEqual(HiProtocol.HTTP_1_1);
    });

    it('protocol_http2', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const resp: HiResponse = new HiResponseBuilder().message('')
        .request(req)
        .code(200)
        .protocol(HiProtocol.HTTP_2)
        .build();
      expect(resp.protocol).assertEqual(HiProtocol.HTTP_2);
    });

    it('builder_header', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const resp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
        .request(req)
        .code(200)
        .header('Content-Type', 'text/html')
        .build();
      expect(resp.header('Content-Type')).assertEqual('text/html');
    });

    it('builder_addHeader', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const resp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
        .request(req)
        .code(200)
        .addHeader('Set-Cookie', 'a=1')
        .addHeader('Set-Cookie', 'b=2')
        .build();
      const cookies: string[] = resp.headers.values('Set-Cookie');
      expect(cookies.length).assertEqual(2);
    });

    it('builder_removeHeader', 0, () => {
      const req: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/'))
        .build();
      const resp: HiResponse = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
        .request(req)
        .code(200)
        .addHeader('X-Custom', 'val')
        .removeHeader('X-Custom')
        .build();
      expect(resp.header('X-Custom')).assertEqual(undefined);
    });
  });

  describe('HiResponseBody extended', () => {
    it('bytes', 0, () => {
      const body: HiResponseBody = HiResponseBody.create(HiMediaType.TEXT_PLAIN, 'AB');
      const b: Uint8Array = body.bytes();
      expect(b.length > 0).assertTrue();
    });

    it('toHexString', 0, () => {
      const body: HiResponseBody = HiResponseBody.create(HiMediaType.TEXT_PLAIN, 'A');
      const hex: string = body.toHexString();
      expect(hex.length > 0).assertTrue();
    });

    it('close_and_isClosed', 0, () => {
      const body: HiResponseBody = HiResponseBody.create(HiMediaType.TEXT_PLAIN, 'hi');
      expect(body.isClosed()).assertFalse();
      body.close();
      expect(body.isClosed()).assertTrue();
    });
  });
}
