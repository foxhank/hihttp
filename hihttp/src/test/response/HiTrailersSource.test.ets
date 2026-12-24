import { describe, it, expect } from '@ohos/hypium';
import { HiTrailersSource } from '../../main/ets/hihttp/response/HiTrailersSource';
import { HiHeaders } from '../../main/ets/hihttp/headers/HiHeaders';

export default function hiTrailersSourceTest() {
  describe('HiTrailersSource', () => {
    it('get_returnsHeaders', 0, () => {
      const h: HiHeaders = HiHeaders.of(['X-Trail', 'value']);
      const ts: HiTrailersSource = new HiTrailersSource(h);
      expect(ts.get().get('X-Trail')).assertEqual('value');
    });

    it('EMPTY_returnsEmptyHeaders', 0, () => {
      expect(HiTrailersSource.EMPTY.get().size).assertEqual(0);
    });
  });
}
