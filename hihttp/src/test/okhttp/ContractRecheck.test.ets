import { HiTagKey } from '../../main/ets/hihttp/request/HiTagKey';
import { describe, it, expect } from '@ohos/hypium';
import { HiCredentials } from '../../main/ets/hihttp/auth/HiCredentials';
import { HiCacheControl } from '../../main/ets/hihttp/cache/HiCacheControl';
import { HiCacheStrategy } from '../../main/ets/hihttp/cache/HiCacheStrategy';
import { HiHeadersBuilder } from '../../main/ets/hihttp/headers/HiHeadersBuilder';
import { HiProtocol } from '../../main/ets/hihttp/protocol/HiProtocol';
import { HiRequest } from '../../main/ets/hihttp/request/HiRequest';
import { HiRequestBody } from '../../main/ets/hihttp/request/HiRequestBody';
import { HiResponseBuilder } from '../../main/ets/hihttp/response/HiResponse';
import { HiUrl } from '../../main/ets/hihttp/url/HiUrl';

export default function contractRecheck() {
  describe('OkHttp 5.3.2 targeted contract regressions', () => {
    it('typed_tag_identity_and_snapshot', 0, () => {
      const key = new HiTagKey<number>();
      const unrelated = new HiTagKey<number>();
      const builder = HiRequest.builder().urlString('https://example.org/').typedTag(key, 42);
      const original = builder.build();
      const copy = original.newBuilder().typedTag<number>(key, undefined).build();
      expect(original.tag(key)).assertEqual(42);
      expect(original.tag(unrelated)).assertUndefined();
      expect(copy.tag(key)).assertUndefined();
      expect(original.newBuilder().build().tag(key)).assertEqual(42);
    });
    it('nullable_url_components_and_host_canonicalization', 0, () => {
      const base = HiUrl.parse('https://bücher.example');
      expect(base.host).assertEqual('xn--bcher-kva.example');
      expect(base.query).assertUndefined();
      expect(base.fragment).assertUndefined();
      const empty = base.newBuilder('?#')?.build();
      expect(empty?.query).assertEqual('');
      expect(empty?.fragment).assertEqual('');
      expect(HiUrl.parse('http://[0:0:0:0:0:0:0:1]/').host).assertEqual('::1');
    });

    it('cache_control_preserves_raw_and_bounds', 0, () => {
      const raw: string = 'no-cache="x"; max-age=2147483648, max-stale, extension';
      const cc = HiCacheControl.parse(raw);
      expect(cc.noCache).assertTrue();
      expect(cc.maxAgeSeconds).assertEqual(2147483647);
      expect(cc.maxStaleSeconds).assertEqual(2147483647);
      expect(cc.toString()).assertEqual(raw);
      expect(HiCacheControl.parse('max-age=12x').maxAgeSeconds).assertEqual(-1);
      expect(HiCacheControl.parse('max-age=-2').maxAgeSeconds).assertEqual(0);
    });

    it('no_cache_and_must_revalidate_require_validation', 0, () => {
      const request = HiRequest.builder().urlString('http://127.0.0.1/').header('Cache-Control', 'max-stale=180').build();
      const now: number = Date.now();
      for (const directive of ['no-cache, max-age=600', 'max-age=0, must-revalidate']) {
        const response = new HiResponseBuilder().request(request).protocol(HiProtocol.HTTP_1_1).message('OK')
          .code(200).header('Cache-Control', directive).header('ETag', '"v1"')
          .sentRequestAtMillis(now).receivedResponseAtMillis(now).build();
        const decision = HiCacheStrategy.compute(now, request, response);
        expect(decision.networkRequest?.header('If-None-Match')).assertEqual('"v1"');
      }
    });

    it('response_builder_rejects_missing_fields_and_nested_network_response', 0, () => {
      const request = HiRequest.builder().urlString('http://127.0.0.1/').build();
      const builder = new HiResponseBuilder().request(request).code(200);
      let rejected: number = 0;
      try { builder.build(); } catch { rejected++; }
      builder.protocol(HiProtocol.HTTP_1_1);
      try { builder.build(); } catch { rejected++; }
      const valid = builder.message('').build();
      const withPrior = valid.newBuilder().priorResponse(valid).build();
      try { builder.networkResponse(withPrior); } catch { rejected++; }
      expect(rejected).assertEqual(3);
    });

    it('headers_support_http_dates_and_trim_field_name', 0, () => {
      const h = new HiHeadersBuilder().addLine(' X : v').add('Date', new Date(0)).build();
      expect(h.get('x')).assertEqual('v');
      expect(h.getDate('Date')).assertEqual(0);
    });

    it('challenge_list_and_token68', 0, () => {
      const req = HiRequest.builder().urlString('http://127.0.0.1/').build();
      const res = new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('').request(req).code(401)
        .addHeader('WWW-Authenticate', 'Basic realm="one", Bearer realm="two"')
        .addHeader('WWW-Authenticate', 'Negotiate YWJjZA==').build();
      const challenges = res.challenges();
      expect(challenges.length).assertEqual(3);
      expect(challenges[1].realm).assertEqual('two');
      expect(challenges[2].token68).assertEqual('YWJjZA==');
      expect(HiCredentials.basic('é', 'x', 'UTF-16LE')).assertEqual('Basic 6QA6AHgA');
    });

    it('byte_body_slice_and_sha256', 0, () => {
      const bytes = new Uint8Array([0, 97, 98, 99, 0]);
      const body = HiRequestBody.create(undefined, bytes, 1, 3);
      expect(body.content).assertEqual('abc');
      expect(body.sha256()[0]).assertEqual(186);
      expect(body.sha256().length).assertEqual(32);
      let rejected: boolean = false;
      try { HiRequestBody.create(undefined, bytes, 1); } catch { rejected = true; }
      expect(rejected).assertTrue();
    });
  });
}
