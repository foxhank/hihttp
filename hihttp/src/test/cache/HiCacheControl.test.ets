import { describe, it, expect } from '@ohos/hypium';
import { HiCacheControl, HiCacheControlBuilder } from '../../main/ets/hihttp/cache/HiCacheControl';

export default function hiCacheControlTest() {
  describe('HiCacheControl', () => {
    it('parse_noCache', 0, () => {
      const cc: HiCacheControl = HiCacheControl.parse('no-cache');
      expect(cc.noCache).assertTrue();
      expect(cc.noStore).assertFalse();
    });

    it('parse_noStore', 0, () => {
      const cc: HiCacheControl = HiCacheControl.parse('no-store');
      expect(cc.noStore).assertTrue();
      expect(cc.noCache).assertFalse();
    });

    it('parse_maxAge', 0, () => {
      const cc: HiCacheControl = HiCacheControl.parse('max-age=3600');
      expect(cc.maxAgeSeconds).assertEqual(3600);
    });

    it('parse_maxStale', 0, () => {
      const cc: HiCacheControl = HiCacheControl.parse('max-stale=60');
      expect(cc.maxStaleSeconds).assertEqual(60);
    });

    it('parse_minFresh', 0, () => {
      const cc: HiCacheControl = HiCacheControl.parse('min-fresh=30');
      expect(cc.minFreshSeconds).assertEqual(30);
    });

    it('parse_onlyIfCached', 0, () => {
      const cc: HiCacheControl = HiCacheControl.parse('only-if-cached');
      expect(cc.onlyIfCached).assertTrue();
    });

    it('parse_mustRevalidate', 0, () => {
      const cc: HiCacheControl = HiCacheControl.parse('must-revalidate');
      expect(cc.mustRevalidate).assertTrue();
    });

    it('parse_noTransform', 0, () => {
      const cc: HiCacheControl = HiCacheControl.parse('no-transform');
      expect(cc.noTransform).assertTrue();
    });

    it('parse_immutable', 0, () => {
      const cc: HiCacheControl = HiCacheControl.parse('immutable');
      expect(cc.immutable).assertTrue();
    });

    it('parse_complex', 0, () => {
      const cc: HiCacheControl = HiCacheControl.parse('no-cache, max-age=0, must-revalidate');
      expect(cc.noCache).assertTrue();
      expect(cc.maxAgeSeconds).assertEqual(0);
      expect(cc.mustRevalidate).assertTrue();
    });

    it('parse_empty', 0, () => {
      const cc: HiCacheControl = HiCacheControl.parse('');
      expect(cc.noCache).assertFalse();
      expect(cc.noStore).assertFalse();
      expect(cc.maxAgeSeconds).assertEqual(-1);
    });

    it('toString_roundtrip', 0, () => {
      const cc: HiCacheControl = new HiCacheControl(true, true, 3600, -1, -1, false, false, false, true, -1, false, false);
      const str: string = cc.toString();
      expect(str.indexOf('no-cache') !== -1).assertTrue();
      expect(str.indexOf('no-store') !== -1).assertTrue();
      expect(str.indexOf('max-age=3600') !== -1).assertTrue();
      expect(str.indexOf('must-revalidate') !== -1).assertTrue();
    });

    it('parse_sMaxAge', 0, () => {
      const cc: HiCacheControl = HiCacheControl.parse('s-maxage=600');
      expect(cc.sMaxAgeSeconds).assertEqual(600);
    });

    it('parse_isPrivate', 0, () => {
      const cc: HiCacheControl = HiCacheControl.parse('private');
      expect(cc.isPrivate).assertTrue();
      expect(cc.isPublic).assertFalse();
    });

    it('parse_isPublic', 0, () => {
      const cc: HiCacheControl = HiCacheControl.parse('public');
      expect(cc.isPublic).assertTrue();
      expect(cc.isPrivate).assertFalse();
    });

    it('builder_build', 0, () => {
      const cc: HiCacheControl = new HiCacheControlBuilder()
        .noCache(true)
        .noStore(true)
        .maxAgeSeconds(300)
        .sMaxAgeSeconds(60)
        .isPrivate(true)
        .build();
      expect(cc.noCache).assertTrue();
      expect(cc.noStore).assertTrue();
      expect(cc.maxAgeSeconds).assertEqual(300);
      expect(cc.sMaxAgeSeconds).assertEqual(60);
      expect(cc.isPrivate).assertTrue();
    });

    it('FORCE_NETWORK', 0, () => {
      expect(HiCacheControl.FORCE_NETWORK.noCache).assertTrue();
      expect(HiCacheControl.FORCE_NETWORK.maxAgeSeconds).assertEqual(-1);
    });

    it('FORCE_CACHE', 0, () => {
      expect(HiCacheControl.FORCE_CACHE.onlyIfCached).assertTrue();
      expect(HiCacheControl.FORCE_CACHE.maxStaleSeconds).assertEqual(2147483647);
    });

    it('parse_quotedMaxAge', 0, () => {
      const cc: HiCacheControl = HiCacheControl.parse('max-age="120"');
      expect(cc.maxAgeSeconds).assertEqual(120);
    });
  });
}
