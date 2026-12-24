import { describe, it, expect } from '@ohos/hypium';
import { HiMultipartReader } from '../../main/ets/hihttp/request/HiMultipartReader';

export default function hiMultipartReaderTest() {
  describe('HiMultipartReader', () => {
    it('boundary_inside_body_is_data', 0, () => {
      const reader = new HiMultipartReader('B', '--B\r\n\r\nx--By\r\n--B--\r\n');
      expect(reader.nextPart()?.body.content).assertEqual('x--By');
      expect(reader.nextPart()).assertEqual(undefined);
    });
    it('nextPart_single', 0, () => {
      const boundary: string = 'boundary123';
      const content: string = '--boundary123\r\nContent-Disposition: form-data; name="field"\r\n\r\nvalue1\r\n--boundary123--\r\n';
      const reader: HiMultipartReader = new HiMultipartReader(boundary, content);
      const part = reader.nextPart();
      expect(part !== undefined).assertTrue();
      if (part !== undefined) {
        expect(part.headers.get('Content-Disposition') !== undefined).assertTrue();
        expect(part.body.content).assertEqual('value1');
      }
      const part2 = reader.nextPart();
      expect(part2).assertEqual(undefined);
    });

    it('nextPart_multiple', 0, () => {
      const boundary: string = 'bound';
      const content: string = '--bound\r\n\r\nfirst\r\n--bound\r\n\r\nsecond\r\n--bound--\r\n';
      const reader: HiMultipartReader = new HiMultipartReader(boundary, content);
      const p1 = reader.nextPart();
      expect(p1 !== undefined).assertTrue();
      if (p1 !== undefined) {
        expect(p1.body.content).assertEqual('first');
      }
      const p2 = reader.nextPart();
      expect(p2 !== undefined).assertTrue();
      if (p2 !== undefined) {
        expect(p2.body.content).assertEqual('second');
      }
      const p3 = reader.nextPart();
      expect(p3).assertEqual(undefined);
    });

    it('nextPart_noBoundary_reports_eof', 0, () => {
      const reader: HiMultipartReader = new HiMultipartReader('xxx', 'no boundary here');
      let failed: boolean = false;
      try { reader.nextPart(); } catch { failed = true; }
      expect(failed).assertTrue();
    });
  });
}
