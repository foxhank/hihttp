import { describe, it, expect } from '@ohos/hypium';
import { HiCallServerInterceptor } from '../../../main/ets/hihttp/interceptor/HiCallServerInterceptor';
import { HiRequest } from '../../../main/ets/hihttp/request/HiRequest';

export default function abilityTest() {
  describe('custom HTTP method', () => {
    it('preserves_extension_method', 0, () => {
      const req: HiRequest = HiRequest.builder().urlString('http://127.0.0.1/').method('PROPFIND', undefined).build();
      expect(HiCallServerInterceptor.toRcpRequest(req).method).assertEqual('PROPFIND');
    });
  });
}
