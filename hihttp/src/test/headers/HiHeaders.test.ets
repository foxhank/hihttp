import { describe, it, expect } from '@ohos/hypium';
import { HiHeaders } from '../../main/ets/hihttp/headers/HiHeaders';
import { HiHeadersBuilder } from '../../main/ets/hihttp/headers/HiHeadersBuilder';

export default function hiHeadersTest() {
  describe('HiHeaders', () => {
    it('of_basic', 0, () => {
      const h: HiHeaders = HiHeaders.of(['Content-Type', 'text/plain', 'Content-Length', '100']);
      expect(h.size).assertEqual(2);
      expect(h.get('Content-Type')).assertEqual('text/plain');
      expect(h.get('Content-Length')).assertEqual('100');
    });
    it('get_caseInsensitive', 0, () => {
      const h: HiHeaders = HiHeaders.of(['Content-Type', 'text/plain']);
      expect(h.get('content-type')).assertEqual('text/plain');
      expect(h.get('CONTENT-TYPE')).assertEqual('text/plain');
    });
    it('get_missing', 0, () => {
      const h: HiHeaders = HiHeaders.of(['Content-Type', 'text/plain']);
      expect(h.get('Accept')).assertEqual(undefined);
    });
    it('getOrEmpty', 0, () => {
      const h: HiHeaders = HiHeaders.of(['Content-Type', 'text/plain']);
      expect(h.getOrEmpty('Accept')).assertEqual('');
    });
    it('values_multi', 0, () => {
      const h: HiHeaders = HiHeaders.of(['Accept', 'text/html', 'Accept', 'application/json']);
      const vals: string[] = h.values('Accept');
      expect(vals.length).assertEqual(2);
      expect(vals[0]).assertEqual('text/html');
      expect(vals[1]).assertEqual('application/json');
    });
    it('get_lastWins', 0, () => {
      const h: HiHeaders = HiHeaders.of(['Accept', 'text/html', 'Accept', 'application/json']);
      expect(h.get('Accept')).assertEqual('application/json');
    });
    it('names_dedup', 0, () => {
      const h: HiHeaders = HiHeaders.of(['Accept', 'text/html', 'Accept', 'json', 'Content-Type', 'text']);
      const names: string[] = h.names();
      expect(names.length).assertEqual(2);
    });
    it('name_value_index', 0, () => {
      const h: HiHeaders = HiHeaders.of(['A', '1', 'B', '2', 'C', '3']);
      expect(h.name(1)).assertEqual('B');
      expect(h.value(1)).assertEqual('2');
    });
    it('of_oddLength_throws', 0, () => {
      let threw: boolean = false;
      try {
        HiHeaders.of(['A', '1', 'B']);
      } catch (e) {
        threw = true;
      }
      expect(threw).assertTrue();
    });
    it('toString_format', 0, () => {
      const h: HiHeaders = HiHeaders.of(['A', '1', 'B', '2']);
      const s: string = h.toString();
      expect(s.indexOf('A: 1') !== -1).assertTrue();
      expect(s.indexOf('B: 2') !== -1).assertTrue();
    });
    it('getDate', 0, () => {
      const h: HiHeaders = HiHeaders.of(['Date', 'Wed, 01 Jan 2024 00:00:00 GMT']);
      const ms: number | undefined = h.getDate('Date');
      expect(ms !== undefined && ms > 0).assertTrue();
    });
    it('getDate_missing', 0, () => {
      const h: HiHeaders = HiHeaders.of(['Content-Type', 'text/plain']);
      expect(h.getDate('Date')).assertEqual(undefined);
    });
    it('getDate_invalid', 0, () => {
      const h: HiHeaders = HiHeaders.of(['Date', 'not-a-date']);
      expect(h.getDate('Date')).assertEqual(undefined);
    });
    it('getInstant', 0, () => {
      const h: HiHeaders = HiHeaders.of(['Date', 'Wed, 01 Jan 2024 00:00:00 GMT']);
      const ms: number | undefined = h.getInstant('Date');
      expect(ms !== undefined && ms > 0).assertTrue();
    });
    it('forEach', 0, () => {
      const h: HiHeaders = HiHeaders.of(['A', '1', 'B', '2']);
      const collectedNames: string[] = [];
      const collectedValues: string[] = [];
      h.forEach((name: string, value: string, _index: number): void => {
        collectedNames.push(name);
        collectedValues.push(value);
      });
      expect(collectedNames.length).assertEqual(2);
      expect(collectedValues.length).assertEqual(2);
    });
  });

  describe('HiHeadersBuilder', () => {
    it('add_basic', 0, () => {
      const h: HiHeaders = new HiHeadersBuilder()
        .add('Content-Type', 'text/html')
        .build();
      expect(h.get('Content-Type')).assertEqual('text/html');
    });
    it('add_caseInsensitive', 0, () => {
      const h: HiHeaders = new HiHeadersBuilder()
        .add('Content-Type', 'text/html')
        .build();
      expect(h.get('content-type')).assertEqual('text/html');
    });
    it('add_trimsValue', 0, () => {
      const h: HiHeaders = new HiHeadersBuilder()
        .add('A', '  hello  ')
        .build();
      expect(h.get('A')).assertEqual('hello');
    });
    it('set_replaces', 0, () => {
      const h: HiHeaders = new HiHeadersBuilder()
        .add('A', 'old')
        .set('A', 'new')
        .build();
      expect(h.get('A')).assertEqual('new');
      expect(h.size).assertEqual(1);
    });
    it('removeAll', 0, () => {
      const h: HiHeaders = new HiHeadersBuilder()
        .add('A', '1')
        .add('A', '2')
        .add('B', '3')
        .removeAll('A')
        .build();
      expect(h.get('A')).assertEqual(undefined);
      expect(h.get('B')).assertEqual('3');
    });
    it('addAll', 0, () => {
      const src: HiHeaders = HiHeaders.of(['A', '1', 'B', '2']);
      const h: HiHeaders = new HiHeadersBuilder()
        .addAll(src)
        .build();
      expect(h.get('A')).assertEqual('1');
      expect(h.get('B')).assertEqual('2');
    });
    it('addLine', 0, () => {
      const h: HiHeaders = new HiHeadersBuilder()
        .addLine('Content-Type: text/plain')
        .build();
      expect(h.get('Content-Type')).assertEqual('text/plain');
    });
    it('addLine_noColon_throws', 0, () => {
      let threw: boolean = false;
      try {
        new HiHeadersBuilder().addLine('NoColonHere');
      } catch (e) {
        threw = true;
      }
      expect(threw).assertTrue();
    });
    it('builder_get', 0, () => {
      const builder: HiHeadersBuilder = new HiHeadersBuilder()
        .add('A', '1')
        .add('B', '2');
      expect(builder.get('A')).assertEqual('1');
    });
    it('newBuilder_roundtrip', 0, () => {
      const h1: HiHeaders = new HiHeadersBuilder()
        .add('A', '1')
        .add('B', '2')
        .build();
      const h2: HiHeaders = h1.newBuilder().build();
      expect(h1.equals(h2)).assertTrue();
    });
  });
}
