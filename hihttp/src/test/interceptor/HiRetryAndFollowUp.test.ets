import { HiProtocol } from '../../main/ets/hihttp/protocol/HiProtocol';
import { describe, it, expect } from '@ohos/hypium';
import { HiRetryAndFollowUpInterceptor } from '../../main/ets/hihttp/interceptor/HiRetryAndFollowUpInterceptor';
import { HiInterceptor } from '../../main/ets/hihttp/interceptor/HiInterceptor';
import { HiChain } from '../../main/ets/hihttp/interceptor/HiInterceptor';
import { HiRealInterceptorChain } from '../../main/ets/hihttp/interceptor/HiRealInterceptorChain';
import { HiRealCall } from '../../main/ets/hihttp/call/HiRealCall';
import { HiCallTimeout } from '../../main/ets/hihttp/call/HiCall';
import { HiRequest } from '../../main/ets/hihttp/request/HiRequest';
import { HiRequestBody } from '../../main/ets/hihttp/request/HiRequestBody';
import { HiResponse } from '../../main/ets/hihttp/response/HiResponse';
import { HiResponseBuilder } from '../../main/ets/hihttp/response/HiResponse';
import { HiResponseBody } from '../../main/ets/hihttp/response/HiResponseBody';
import { HiHeadersBuilder } from '../../main/ets/hihttp/headers/HiHeadersBuilder';
import { HiMediaType } from '../../main/ets/hihttp/headers/HiMediaType';
import { HiUrl } from '../../main/ets/hihttp/url/HiUrl';
import { HiAuthenticator } from '../../main/ets/hihttp/auth/HiAuthenticator';
import { HiRoute } from '../../main/ets/hihttp/auth/HiRoute';

// 脚本化拦截器：记录每个到达的请求，并按序返回预设响应
class ScriptedInterceptor implements HiInterceptor {
  readonly requests: HiRequest[] = [];
  private readonly responses: HiResponse[];

  constructor(responses: HiResponse[]) {
    this.responses = responses;
  }

  async intercept(chain: HiChain): Promise<HiResponse> {
    this.requests.push(chain.request());
    const idx: number = this.requests.length - 1;
    if (idx < this.responses.length) {
      return this.responses[idx];
    }
    return this.responses[this.responses.length - 1];
  }
}

class BearerRetryAuthenticator implements HiAuthenticator {
  authCalls: number = 0;

  authenticate(route: HiRoute, response: HiResponse): HiRequest | undefined {
    this.authCalls++;
    return response.request.newBuilder().header('Authorization', 'Bearer new-token').build();
  }
}

class NoopAuthenticator implements HiAuthenticator {
  authenticate(route: HiRoute, response: HiResponse): HiRequest | undefined {
    return undefined;
  }
}

class AlwaysAuthenticator implements HiAuthenticator {
  authCalls: number = 0;

  authenticate(route: HiRoute, response: HiResponse): HiRequest | undefined {
    this.authCalls++;
    return response.request.newBuilder().header('Authorization', 'Bearer again').build();
  }
}

// 永不完成的拦截器，用于验证 callTimeout
class HangingInterceptor implements HiInterceptor {
  async intercept(chain: HiChain): Promise<HiResponse> {
    return await new Promise<HiResponse>((resolve: (r: HiResponse) => void) => {
      resolve;
    });
  }
}

function redirectResponse(code: number, location: string, request: HiRequest): HiResponse {
  return new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
    .request(request)
    .code(code)
    .headers(new HiHeadersBuilder().add('Location', location).build())
    .body(HiResponseBody.empty())
    .build();
}

function plainResponse(code: number, request: HiRequest): HiResponse {
  return new HiResponseBuilder().protocol(HiProtocol.HTTP_1_1).message('')
    .request(request)
    .code(code)
    .headers(new HiHeadersBuilder().build())
    .body(HiResponseBody.empty())
    .build();
}

// 新拦截器会经 chain.call() 检查取消状态，必须传入真实 call
function chainFor(scripted: ScriptedInterceptor, initial: HiRequest, call?: HiRealCall): HiRealInterceptorChain {
  const callInstance: HiRealCall = call !== undefined
    ? call
    : new HiRealCall(initial, [scripted], new HiCallTimeout(0, 0, 0, 0), undefined);
  return new HiRealInterceptorChain([scripted], 0, initial, callInstance, 0, 0, 0);
}

export default function hiRetryAndFollowUpTest() {
  describe('HiRetryAndFollowUp redirect matrix', () => {
    it('post_301_converts_to_get_and_strips_body_headers', 0, async () => {
      const initial: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/a'))
        .header('Authorization', 'Bearer token')
        .post(HiRequestBody.create(HiMediaType.TEXT_PLAIN, 'payload'))
        .build();
      const scripted: ScriptedInterceptor = new ScriptedInterceptor([
        redirectResponse(301, '/b', initial),
        plainResponse(200, initial)
      ]);
      const interceptor: HiRetryAndFollowUpInterceptor = new HiRetryAndFollowUpInterceptor(true, true);
      const final: HiResponse = await interceptor.intercept(chainFor(scripted, initial));
      expect(final.code).assertEqual(200);
      expect(scripted.requests.length).assertEqual(2);
      expect(scripted.requests[1].method).assertEqual('GET');
      expect(scripted.requests[1].url.encodedPath).assertEqual('/b');
      expect(scripted.requests[1].body === undefined).assertTrue();
      expect(scripted.requests[1].header('Content-Length') === undefined).assertTrue();
      expect(scripted.requests[1].header('Content-Type') === undefined).assertTrue();
    });

    it('post_307_keeps_method_and_body', 0, async () => {
      const initial: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/a'))
        .post(HiRequestBody.create(HiMediaType.TEXT_PLAIN, 'payload'))
        .build();
      const scripted: ScriptedInterceptor = new ScriptedInterceptor([
        redirectResponse(307, '/b', initial),
        plainResponse(200, initial)
      ]);
      const interceptor: HiRetryAndFollowUpInterceptor = new HiRetryAndFollowUpInterceptor(true, true);
      await interceptor.intercept(chainFor(scripted, initial));
      expect(scripted.requests[1].method).assertEqual('POST');
      expect(scripted.requests[1].body !== undefined).assertTrue();
      expect(scripted.requests[1].body !== undefined && scripted.requests[1].body.content === 'payload').assertTrue();
    });

    it('head_303_stays_head', 0, async () => {
      const initial: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/a'))
        .head()
        .build();
      const scripted: ScriptedInterceptor = new ScriptedInterceptor([
        redirectResponse(303, '/b', initial),
        plainResponse(200, initial)
      ]);
      const interceptor: HiRetryAndFollowUpInterceptor = new HiRetryAndFollowUpInterceptor(true, true);
      await interceptor.intercept(chainFor(scripted, initial));
      expect(scripted.requests[1].method).assertEqual('HEAD');
    });

    it('prior_response_chain_built', 0, async () => {
      const initial: HiRequest = HiRequest.builder().url(HiUrl.parse('https://example.com/a')).build();
      const scripted: ScriptedInterceptor = new ScriptedInterceptor([
        redirectResponse(301, '/b', initial),
        redirectResponse(302, '/c', initial.newBuilder().url(HiUrl.parse('https://example.com/b')).build()),
        plainResponse(200, initial)
      ]);
      const interceptor: HiRetryAndFollowUpInterceptor = new HiRetryAndFollowUpInterceptor(true, true);
      const final: HiResponse = await interceptor.intercept(chainFor(scripted, initial));
      expect(final.priorResponse !== undefined).assertTrue();
      expect(final.priorResponse !== undefined && final.priorResponse.code).assertEqual(302);
      expect(final.priorResponse !== undefined && final.priorResponse.priorResponse !== undefined).assertTrue();
      expect(final.priorResponse !== undefined && final.priorResponse.priorResponse !== undefined
        && final.priorResponse.priorResponse.code).assertEqual(301);
    });

    it('followRedirects_false_returns_redirect_as_is', 0, async () => {
      const initial: HiRequest = HiRequest.builder().url(HiUrl.parse('https://example.com/a')).build();
      const scripted: ScriptedInterceptor = new ScriptedInterceptor([
        redirectResponse(302, '/b', initial)
      ]);
      const interceptor: HiRetryAndFollowUpInterceptor = new HiRetryAndFollowUpInterceptor(false, true);
      const final: HiResponse = await interceptor.intercept(chainFor(scripted, initial));
      expect(final.code).assertEqual(302);
      expect(scripted.requests.length).assertEqual(1);
    });

    it('ssl_redirect_disallowed_stops', 0, async () => {
      const initial: HiRequest = HiRequest.builder().url(HiUrl.parse('https://example.com/a')).build();
      const scripted: ScriptedInterceptor = new ScriptedInterceptor([
        redirectResponse(302, 'http://example.com/b', initial)
      ]);
      const interceptor: HiRetryAndFollowUpInterceptor = new HiRetryAndFollowUpInterceptor(true, false);
      const final: HiResponse = await interceptor.intercept(chainFor(scripted, initial));
      expect(final.code).assertEqual(302);
      expect(scripted.requests.length).assertEqual(1);
    });

    it('ssl_redirect_allowed_follows', 0, async () => {
      const initial: HiRequest = HiRequest.builder().url(HiUrl.parse('https://example.com/a')).build();
      const scripted: ScriptedInterceptor = new ScriptedInterceptor([
        redirectResponse(302, 'http://example.com/b', initial),
        plainResponse(200, initial)
      ]);
      const interceptor: HiRetryAndFollowUpInterceptor = new HiRetryAndFollowUpInterceptor(true, true);
      const final: HiResponse = await interceptor.intercept(chainFor(scripted, initial));
      expect(final.code).assertEqual(200);
      expect(scripted.requests[1].url.isHttps).assertFalse();
    });

    it('cross_host_strips_authorization', 0, async () => {
      const initial: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/a'))
        .header('Authorization', 'Bearer token')
        .build();
      const scripted: ScriptedInterceptor = new ScriptedInterceptor([
        redirectResponse(302, 'https://other.com/b', initial),
        plainResponse(200, initial)
      ]);
      const interceptor: HiRetryAndFollowUpInterceptor = new HiRetryAndFollowUpInterceptor(true, true);
      await interceptor.intercept(chainFor(scripted, initial));
      expect(scripted.requests[1].header('Authorization') === undefined).assertTrue();
    });

    it('same_host_keeps_authorization', 0, async () => {
      const initial: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/a'))
        .header('Authorization', 'Bearer token')
        .build();
      const scripted: ScriptedInterceptor = new ScriptedInterceptor([
        redirectResponse(302, '/b', initial),
        plainResponse(200, initial)
      ]);
      const interceptor: HiRetryAndFollowUpInterceptor = new HiRetryAndFollowUpInterceptor(true, true);
      await interceptor.intercept(chainFor(scripted, initial));
      expect(scripted.requests[1].header('Authorization')).assertEqual('Bearer token');
    });

    it('too_many_followups_throws', 0, async () => {
      const initial: HiRequest = HiRequest.builder().url(HiUrl.parse('https://example.com/a')).build();
      const scripted: ScriptedInterceptor = new ScriptedInterceptor([
        redirectResponse(301, '/loop', initial)
      ]);
      const interceptor: HiRetryAndFollowUpInterceptor = new HiRetryAndFollowUpInterceptor(true, true);
      let threw: boolean = false;
      try {
        await interceptor.intercept(chainFor(scripted, initial));
      } catch (e) {
        threw = true;
      }
      expect(threw).assertTrue();
      // 首次 + 20 次跟随 = 21 个请求
      expect(scripted.requests.length).assertEqual(21);
    });

    it('put_301_becomes_get', 0, async () => {
      const initial: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/a'))
        .put(HiRequestBody.create(HiMediaType.TEXT_PLAIN, 'payload'))
        .build();
      const scripted: ScriptedInterceptor = new ScriptedInterceptor([
        redirectResponse(301, '/b', initial),
        plainResponse(200, initial)
      ]);
      const interceptor: HiRetryAndFollowUpInterceptor = new HiRetryAndFollowUpInterceptor(true, true);
      await interceptor.intercept(chainFor(scripted, initial));
      expect(scripted.requests[1].method).assertEqual('GET');
      expect(scripted.requests[1].body).assertEqual(undefined);
    });

    it('post_302_converts_to_get', 0, async () => {
      const initial: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/a'))
        .post(HiRequestBody.create(HiMediaType.TEXT_PLAIN, 'payload'))
        .build();
      const scripted: ScriptedInterceptor = new ScriptedInterceptor([
        redirectResponse(302, '/b', initial),
        plainResponse(200, initial)
      ]);
      const interceptor: HiRetryAndFollowUpInterceptor = new HiRetryAndFollowUpInterceptor(true, true);
      await interceptor.intercept(chainFor(scripted, initial));
      expect(scripted.requests[1].method).assertEqual('GET');
      expect(scripted.requests[1].body === undefined).assertTrue();
    });

    it('scheme_change_strips_authorization', 0, async () => {
      const initial: HiRequest = HiRequest.builder()
        .url(HiUrl.parse('https://example.com/a'))
        .header('Authorization', 'Bearer token')
        .build();
      const scripted: ScriptedInterceptor = new ScriptedInterceptor([
        redirectResponse(302, 'http://example.com/b', initial),
        plainResponse(200, initial)
      ]);
      const interceptor: HiRetryAndFollowUpInterceptor = new HiRetryAndFollowUpInterceptor(true, true);
      await interceptor.intercept(chainFor(scripted, initial));
      expect(scripted.requests[1].header('Authorization') === undefined).assertTrue();
    });

    it('protocol_relative_location_follows_link_host', 0, async () => {
      const initial: HiRequest = HiRequest.builder().url(HiUrl.parse('https://example.com/a')).build();
      const scripted: ScriptedInterceptor = new ScriptedInterceptor([
        redirectResponse(302, '//cdn.example.com/b', initial),
        plainResponse(200, initial)
      ]);
      const interceptor: HiRetryAndFollowUpInterceptor = new HiRetryAndFollowUpInterceptor(true, true);
      const final: HiResponse = await interceptor.intercept(chainFor(scripted, initial));
      expect(final.code).assertEqual(200);
      expect(scripted.requests[1].url.host).assertEqual('cdn.example.com');
      expect(scripted.requests[1].url.isHttps).assertTrue();
    });
  });

  describe('HiRetryAndFollowUp authenticator', () => {
    it('401_triggers_authenticate_once', 0, async () => {
      const initial: HiRequest = HiRequest.builder().url(HiUrl.parse('https://example.com/a')).build();
      const scripted: ScriptedInterceptor = new ScriptedInterceptor([
        plainResponse(401, initial),
        plainResponse(200, initial)
      ]);
      const auth: BearerRetryAuthenticator = new BearerRetryAuthenticator();
      const interceptor: HiRetryAndFollowUpInterceptor = new HiRetryAndFollowUpInterceptor(true, true, auth);
      const final: HiResponse = await interceptor.intercept(chainFor(scripted, initial));
      expect(final.code).assertEqual(200);
      expect(scripted.requests.length).assertEqual(2);
      expect(scripted.requests[1].header('Authorization')).assertEqual('Bearer new-token');
      expect(auth.authCalls).assertEqual(1);
    });

    it('401_authenticator_gives_up_returns_response', 0, async () => {
      const initial: HiRequest = HiRequest.builder().url(HiUrl.parse('https://example.com/a')).build();
      const scripted: ScriptedInterceptor = new ScriptedInterceptor([
        plainResponse(401, initial)
      ]);
      const interceptor: HiRetryAndFollowUpInterceptor = new HiRetryAndFollowUpInterceptor(true, true, new NoopAuthenticator());
      const final: HiResponse = await interceptor.intercept(chainFor(scripted, initial));
      expect(final.code).assertEqual(401);
      expect(scripted.requests.length).assertEqual(1);
    });

    it('401_authentication_loop_stops_at_followup_limit', 0, async () => {
      const initial: HiRequest = HiRequest.builder().url(HiUrl.parse('https://example.com/a')).build();
      const scripted: ScriptedInterceptor = new ScriptedInterceptor([
        plainResponse(401, initial),
        plainResponse(401, initial)
      ]);
      const auth: AlwaysAuthenticator = new AlwaysAuthenticator();
      const interceptor: HiRetryAndFollowUpInterceptor = new HiRetryAndFollowUpInterceptor(true, true, auth);
      let message: string = '';
      try {
        await interceptor.intercept(chainFor(scripted, initial));
      } catch (e) {
        if (e instanceof Error) { message = e.message; }
      }
      expect(message).assertEqual('Too many follow-up requests: 21');
      expect(auth.authCalls).assertEqual(21);
      expect(scripted.requests.length).assertEqual(21);
    });

    it('no_authenticator_401_passthrough', 0, async () => {
      const initial: HiRequest = HiRequest.builder().url(HiUrl.parse('https://example.com/a')).build();
      const scripted: ScriptedInterceptor = new ScriptedInterceptor([
        plainResponse(401, initial)
      ]);
      const interceptor: HiRetryAndFollowUpInterceptor = new HiRetryAndFollowUpInterceptor(true, true);
      const final: HiResponse = await interceptor.intercept(chainFor(scripted, initial));
      expect(final.code).assertEqual(401);
      expect(scripted.requests.length).assertEqual(1);
    });
  });

  describe('cancel and callTimeout', () => {
    it('canceled_call_throws', 0, async () => {
      const initial: HiRequest = HiRequest.builder().url(HiUrl.parse('https://example.com/a')).build();
      const scripted: ScriptedInterceptor = new ScriptedInterceptor([
        plainResponse(200, initial)
      ]);
      const call: HiRealCall = new HiRealCall(initial, [scripted], new HiCallTimeout(0, 0, 0, 0), undefined);
      call.cancel();
      const interceptor: HiRetryAndFollowUpInterceptor = new HiRetryAndFollowUpInterceptor(true, true);
      let threw: boolean = false;
      try {
        await interceptor.intercept(chainFor(scripted, initial, call));
      } catch (e) {
        threw = true;
      }
      expect(threw).assertTrue();
    });
  });

  describe('callTimeout', () => {
    it('call_timeout_fires_and_rejects', 0, async () => {
      const initial: HiRequest = HiRequest.builder().url(HiUrl.parse('https://example.com/a')).build();
      const hanging: HangingInterceptor = new HangingInterceptor();
      const call: HiRealCall = new HiRealCall(initial, [hanging], new HiCallTimeout(50, 0, 0, 0), undefined);
      let message: string = '';
      try {
        await call.execute();
      } catch (e) {
        message = e instanceof Error ? e.message : '';
      }
      expect(message.indexOf('call timeout') === 0).assertTrue();
      expect(call.isCanceled()).assertTrue();
    });
  });
}
