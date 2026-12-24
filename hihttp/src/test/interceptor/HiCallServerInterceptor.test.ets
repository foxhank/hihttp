import { describe, it, expect } from '@ohos/hypium';
import { HiCallServerInterceptor } from '../../main/ets/hihttp/interceptor/HiCallServerInterceptor';
import { HiProtocol } from '../../main/ets/hihttp/protocol/HiProtocol';
import { HiHeadersBuilder } from '../../main/ets/hihttp/headers/HiHeadersBuilder';
import { HiHeaders } from '../../main/ets/hihttp/headers/HiHeaders';

export default function hiCallServerInterceptorTest() {
  describe('protocolFromRcp', () => {
    it('undefined_falls_back_to_http11', 0, () => {
      expect(HiCallServerInterceptor.protocolFromRcp(undefined)).assertEqual(HiProtocol.HTTP_1_1);
    });

    it('http11_mapped', 0, () => {
      expect(HiCallServerInterceptor.protocolFromRcp('HTTP/1.1')).assertEqual(HiProtocol.HTTP_1_1);
    });

    it('http10_mapped', 0, () => {
      expect(HiCallServerInterceptor.protocolFromRcp('HTTP/1.0')).assertEqual(HiProtocol.HTTP_1_0);
    });

    it('http2_mapped', 0, () => {
      expect(HiCallServerInterceptor.protocolFromRcp('HTTP/2')).assertEqual(HiProtocol.HTTP_2);
      expect(HiCallServerInterceptor.protocolFromRcp('h2')).assertEqual(HiProtocol.HTTP_2);
    });

    it('http3_mapped', 0, () => {
      expect(HiCallServerInterceptor.protocolFromRcp('HTTP/3')).assertEqual(HiProtocol.HTTP_3);
      expect(HiCallServerInterceptor.protocolFromRcp('h3-29')).assertEqual(HiProtocol.HTTP_3);
    });

    it('unknown_falls_back_to_http11', 0, () => {
      expect(HiCallServerInterceptor.protocolFromRcp('weird')).assertEqual(HiProtocol.HTTP_1_1);
    });
  });

  describe('bodyBytesFrom', () => {
    it('undefined_yields_empty', 0, () => {
      const bytes: Uint8Array = HiCallServerInterceptor.bodyBytesFrom(undefined);
      expect(bytes.length).assertEqual(0);
    });

    it('binary_body_not_corrupted', 0, () => {
      const data: ArrayBuffer = new ArrayBuffer(4);
      const view: Uint8Array = new Uint8Array(data);
      view[0] = 0x00;
      view[1] = 0xFF;
      view[2] = 0x89;
      view[3] = 0x50;
      const bytes: Uint8Array = HiCallServerInterceptor.bodyBytesFrom(data);
      expect(bytes.length).assertEqual(4);
      expect(bytes[0]).assertEqual(0);
      expect(bytes[1]).assertEqual(0xFF);
      expect(bytes[2]).assertEqual(0x89);
      expect(bytes[3]).assertEqual(0x50);
    });
  });

  describe('mediaTypeFromHeaders', () => {
    it('parses_content_type', 0, () => {
      const headers: HiHeaders = new HiHeadersBuilder().add('Content-Type', 'application/json').build();
      const mt = HiCallServerInterceptor.mediaTypeFromHeaders(headers);
      expect(mt !== undefined).assertTrue();
      if (mt !== undefined) {
        expect(mt.subtype).assertEqual('json');
      }
    });

    it('missing_content_type_yields_undefined', 0, () => {
      const headers: HiHeaders = new HiHeadersBuilder().build();
      expect(HiCallServerInterceptor.mediaTypeFromHeaders(headers) === undefined).assertTrue();
    });
  });

  describe('multi value headers', () => {
    it('values_collected', 0, () => {
      const headers: HiHeaders = new HiHeadersBuilder()
        .add('Set-Cookie', 'a=1')
        .add('Set-Cookie', 'b=2')
        .build();
      expect(headers.values('set-cookie').length).assertEqual(2);
      // OkHttp 语义：get() 返回同名多值头的最后一个值
      expect(headers.get('SET-COOKIE')).assertEqual('b=2');
    });
  });


}
