import { describe, it, expect } from '@ohos/hypium';
import { HiCookieDateParser } from '../../main/ets/hihttp/cookie/HiCookieDateParser';

export default function hiCookieDateParserTest() {
  describe('HiCookieDateParser', () => {
    it('parse_rfc1123', 0, () => {
      const ts: number = HiCookieDateParser.parse('Sun, 06 Nov 1994 08:49:37 GMT');
      expect(ts > 0).assertTrue();
      const date: Date = new Date(ts);
      expect(date.getUTCFullYear()).assertEqual(1994);
      expect(date.getUTCMonth()).assertEqual(10);
      expect(date.getUTCDate()).assertEqual(6);
    });
    it('parse_rfc1036', 0, () => {
      const ts: number = HiCookieDateParser.parse('Sunday, 06-Nov-94 08:49:37 GMT');
      expect(ts > 0).assertTrue();
      const date: Date = new Date(ts);
      expect(date.getUTCFullYear()).assertEqual(1994);
    });
    it('parse_asctime', 0, () => {
      const ts: number = HiCookieDateParser.parse('Sun Nov  6 08:49:37 1994');
      expect(ts > 0).assertTrue();
      const date: Date = new Date(ts);
      expect(date.getUTCFullYear()).assertEqual(1994);
    });
    it('parse_year2digit_70s', 0, () => {
      const ts: number = HiCookieDateParser.parse('Wed, 01 Jan 75 00:00:00 GMT');
      const date: Date = new Date(ts);
      expect(date.getUTCFullYear()).assertEqual(1975);
    });
    it('parse_year2digit_00s', 0, () => {
      const ts: number = HiCookieDateParser.parse('Wed, 01 Jan 20 00:00:00 GMT');
      const date: Date = new Date(ts);
      expect(date.getUTCFullYear()).assertEqual(2020);
    });
    it('parse_invalid_returns_minus1', 0, () => {
      const ts: number = HiCookieDateParser.parse('not a date');
      expect(ts).assertEqual(-1);
    });
    it('parse_dayOutOfRange_returns_minus1', 0, () => {
      const ts: number = HiCookieDateParser.parse('Wed, 32 Jan 2020 00:00:00 GMT');
      expect(ts).assertEqual(-1);
    });
    it('parse_monthNames', 0, () => {
      const months: string[] = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      for (let i: number = 0; i < months.length; i++) {
        const ts: number = HiCookieDateParser.parse('01 ' + months[i] + ' 2020 00:00:00 GMT');
        expect(ts > 0).assertTrue();
        const date: Date = new Date(ts);
        expect(date.getUTCMonth()).assertEqual(i);
      }
    });
    it('parse_yearOutOfRange_rejected', 0, () => {
      // RFC 6265 5.1.1: year outside 1601..9999 fails
      // 1601 early than Unix epoch: valid parse yields a negative timestamp
      expect(HiCookieDateParser.parse('01 Jan 1500 00:00:00 GMT')).assertEqual(-1);
      expect(HiCookieDateParser.parse('01 Jan 1601 00:00:00 GMT') !== -1).assertTrue();
      expect(HiCookieDateParser.parse('01 Jan 10000 00:00:00 GMT')).assertEqual(-1);
    });
  });
}
