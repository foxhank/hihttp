import { describe, it, expect } from '@ohos/hypium';
import { HiCallTimeout } from '../../main/ets/hihttp/call/HiCall';

export default function hiCallTest() {
  describe('HiCallTimeout', () => {
    it('constructor', 0, () => {
      const t: HiCallTimeout = new HiCallTimeout(30, 15, 20, 10);
      expect(t.callTimeoutMillis).assertEqual(30);
      expect(t.readTimeoutMillis).assertEqual(15);
      expect(t.writeTimeoutMillis).assertEqual(20);
      expect(t.connectTimeoutMillis).assertEqual(10);
    });
    it('defaults', 0, () => {
      const t: HiCallTimeout = new HiCallTimeout(0, 30, 30, 30);
      expect(t.callTimeoutMillis).assertEqual(0);
      expect(t.readTimeoutMillis).assertEqual(30);
    });
  });
}
