import { describe, it, expect } from '@ohos/hypium';
import { HiMediaType } from '../../main/ets/hihttp/headers/HiMediaType';

export default function hiMediaTypeTest() {
  describe('HiMediaType', () => {
    it('parse_simple', 0, () => {
      const mt: HiMediaType = HiMediaType.get('text/plain');
      expect(mt.type).assertEqual('text');
      expect(mt.subtype).assertEqual('plain');
    });
    it('parse_with_charset', 0, () => {
      const mt: HiMediaType = HiMediaType.get('text/html; charset=utf-8');
      expect(mt.type).assertEqual('text');
      expect(mt.subtype).assertEqual('html');
      expect(mt.charset).assertEqual('utf-8');
    });
    it('parse_with_quoted_param', 0, () => {
      const mt: HiMediaType = HiMediaType.get('text/plain; boundary="abc def"');
      expect(mt.parameter('boundary')).assertEqual('abc def');
    });
    it('parse_with_multiple_params', 0, () => {
      const mt: HiMediaType = HiMediaType.get('multipart/form-data; boundary=----abc; charset=utf-8');
      expect(mt.parameter('boundary')).assertEqual('----abc');
      expect(mt.charset).assertEqual('utf-8');
    });
    it('mediaType_composite', 0, () => {
      const mt: HiMediaType = HiMediaType.get('application/json');
      expect(mt.mediaType).assertEqual('application/json');
    });
    it('withParameter_add', 0, () => {
      const mt: HiMediaType = HiMediaType.TEXT_PLAIN.withParameter('charset', 'utf-8');
      expect(mt.charset).assertEqual('utf-8');
    });
    it('withParameter_replace', 0, () => {
      const mt: HiMediaType = HiMediaType.get('text/plain; charset=ascii').withParameter('charset', 'utf-8');
      expect(mt.charset).assertEqual('utf-8');
    });
    it('withCharset', 0, () => {
      const mt: HiMediaType = HiMediaType.TEXT_PLAIN.withCharset('iso-8859-1');
      expect(mt.charset).assertEqual('iso-8859-1');
    });
    it('withoutCharset', 0, () => {
      const mt: HiMediaType = HiMediaType.get('text/plain; charset=utf-8').withoutCharset();
      expect(mt.charset).assertEqual('');
    });
    it('toString_simple', 0, () => {
      const mt: HiMediaType = HiMediaType.get('text/plain');
      expect(mt.toString()).assertEqual('text/plain');
    });
    it('toString_with_charset', 0, () => {
      const mt: HiMediaType = HiMediaType.get('text/html; charset=utf-8');
      expect(mt.toString().indexOf('charset=utf-8') !== -1).assertTrue();
    });
    it('toString_with_quoted', 0, () => {
      const mt: HiMediaType = HiMediaType.get('text/plain').withParameter('boundary', 'abc def');
      expect(mt.toString().indexOf('"abc def"') !== -1).assertTrue();
    });
    it('equals_same', 0, () => {
      const a: HiMediaType = HiMediaType.get('text/plain; charset=utf-8');
      const b: HiMediaType = HiMediaType.get('text/plain; charset=utf-8');
      expect(a.equals(b)).assertTrue();
    });
    it('equals_diff', 0, () => {
      expect(HiMediaType.TEXT_PLAIN.equals(HiMediaType.APPLICATION_JSON)).assertFalse();
    });
    it('constants_type', 0, () => {
      expect(HiMediaType.APPLICATION_JSON.type).assertEqual('application');
      expect(HiMediaType.APPLICATION_JSON.subtype).assertEqual('json');
      expect(HiMediaType.FORM_URL_ENCODED.mediaType).assertEqual('application/x-www-form-urlencoded');
      expect(HiMediaType.MULTIPART_FORM_DATA.mediaType).assertEqual('multipart/form-data');
    });
    it('parse_caseInsensitive', 0, () => {
      const mt: HiMediaType = HiMediaType.get('TEXT/HTML; CHARSET=UTF-8');
      expect(mt.type).assertEqual('text');
      expect(mt.subtype).assertEqual('html');
      expect(mt.charset).assertEqual('UTF-8');
    });

    it('parse_missingSlash_throws', 0, () => {
      let threw: boolean = false;
      try {
        HiMediaType.get('bogus');
      } catch (e) {
        threw = true;
      }
      expect(threw).assertTrue();
    });

    it('toString_escapes_quoted_value', 0, () => {
      // 输出侧转义反斜杠与引号（解析侧与 OkHttp 一致，不做转义回读）
      const mt: HiMediaType = HiMediaType.get('multipart/form-data').withParameter('boundary', 'a\"b');
      const text2: string = mt.toString();
      expect(text2.indexOf('\\"') !== -1).assertTrue();
      expect(text2.indexOf('a\\"b') !== -1).assertTrue();
    });
  });
}
