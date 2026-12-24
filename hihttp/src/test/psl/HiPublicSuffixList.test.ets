import { describe, it, expect } from '@ohos/hypium';
import { HiUrl } from '../../main/ets/hihttp/url/HiUrl';
import { HiPublicSuffixList } from '../../main/ets/hihttp/psl/HiPublicSuffixList';

export default function hiPslTest() {
  describe('HiPublicSuffixList', () => {
    const psl: HiPublicSuffixList = HiPublicSuffixList.DEFAULT;

    it('getEffectiveTldPlusOne_com', 0, () => {
      const result: string | undefined = psl.getEffectiveTldPlusOne('www.example.com');
      expect(result).assertEqual('example.com');
    });

    it('getEffectiveTldPlusOne_co_uk', 0, () => {
      const result: string | undefined = psl.getEffectiveTldPlusOne('www.example.co.uk');
      expect(result).assertEqual('example.co.uk');
    });

    it('getEffectiveTldPlusOne_barePublicSuffix', 0, () => {
      const result: string | undefined = psl.getEffectiveTldPlusOne('com');
      expect(result).assertEqual(undefined);
    });

    it('getEffectiveTldPlusOne_localhost', 0, () => {
      const result: string | undefined = psl.getEffectiveTldPlusOne('localhost');
      expect(result).assertEqual(undefined);
    });

    it('isPublicSuffix_com', 0, () => {
      expect(psl.isPublicSuffix('com')).assertTrue();
    });

    it('isPublicSuffix_co_uk', 0, () => {
      expect(psl.isPublicSuffix('co.uk')).assertTrue();
    });

    it('isPublicSuffix_notPublic', 0, () => {
      expect(psl.isPublicSuffix('example.com')).assertFalse();
    });
  });
}
