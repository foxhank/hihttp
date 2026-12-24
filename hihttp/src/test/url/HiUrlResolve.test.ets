import { describe, it, expect } from '@ohos/hypium';
import { HiUrl } from '../../main/ets/hihttp/url/HiUrl';
import { HiUrlCodec } from '../../main/ets/hihttp/url/HiUrlCodec';

export default function hiUrlResolveTest() {
  describe('HiUrl resolve', () => {
    it('resolve_protocol_relative_keeps_link_host', 0, () => {
      const base: HiUrl = HiUrl.parse('https://example.com/a');
      const resolved: HiUrl | undefined = base.resolve('//cdn.example.com/b?q=1');
      expect(resolved !== undefined).assertTrue();
      expect(resolved !== undefined && resolved.host).assertEqual('cdn.example.com');
      expect(resolved !== undefined && resolved.encodedPath).assertEqual('/b');
      expect(resolved !== undefined && resolved.encodedQuery).assertEqual('q=1');
    });

    it('resolve_protocol_relative_inherits_base_scheme', 0, () => {
      const base: HiUrl = HiUrl.parse('https://example.com/a');
      const resolved: HiUrl | undefined = base.resolve('//cdn.example.com/b');
      expect(resolved !== undefined && resolved.scheme).assertEqual('https');
    });

    it('resolve_absolute_link_wins', 0, () => {
      const base: HiUrl = HiUrl.parse('https://example.com/a');
      const resolved: HiUrl | undefined = base.resolve('http://other.com/x');
      expect(resolved !== undefined && resolved.toString()).assertEqual('http://other.com/x');
    });

    it('resolve_relative_path_merges', 0, () => {
      const base: HiUrl = HiUrl.parse('https://example.com/dir/page');
      const resolved: HiUrl | undefined = base.resolve('sub/item');
      expect(resolved !== undefined && resolved.encodedPath).assertEqual('/dir/sub/item');
    });

    it('resolve_dotdot_pops_segment', 0, () => {
      const base: HiUrl = HiUrl.parse('https://example.com/dir/page');
      const resolved: HiUrl | undefined = base.resolve('../up');
      expect(resolved !== undefined && resolved.encodedPath).assertEqual('/up');
    });

    it('resolve_query_only_keeps_path', 0, () => {
      const base: HiUrl = HiUrl.parse('https://example.com/a?old=1#frag');
      const resolved: HiUrl | undefined = base.resolve('?new=2');
      expect(resolved !== undefined && resolved.encodedPath).assertEqual('/a');
      expect(resolved !== undefined && resolved.encodedQuery).assertEqual('new=2');
    });

    it('resolve_empty_drops_fragment', 0, () => {
      const base: HiUrl = HiUrl.parse('https://example.com/a#frag');
      const resolved: HiUrl | undefined = base.resolve('');
      expect(resolved !== undefined && resolved.toString()).assertEqual('https://example.com/a');
    });

    it('resolve_invalid_link_returns_undefined', 0, () => {
      const base: HiUrl = HiUrl.parse('https://example.com/a');
      const resolved: HiUrl | undefined = base.resolve('http://bad-host:99999/x');
      expect(resolved === undefined).assertTrue();
    });
  });

  describe('HiUrl authority validation', () => {
    it('parse_rejects_port_out_of_range', 0, () => {
      let threw: boolean = false;
      try {
        HiUrl.parse('http://example.com:99999/');
      } catch (e) {
        threw = true;
      }
      expect(threw).assertTrue();
    });

    it('parse_rejects_port_non_numeric', 0, () => {
      let threw: boolean = false;
      try {
        HiUrl.parse('http://example.com:80abc/');
      } catch (e) {
        threw = true;
      }
      expect(threw).assertTrue();
    });

    it('parse_rejects_port_zero', 0, () => {
      let threw: boolean = false;
      try {
        HiUrl.parse('http://example.com:0/');
      } catch (e) {
        threw = true;
      }
      expect(threw).assertTrue();
    });

    it('parse_rejects_host_with_space', 0, () => {
      let threw: boolean = false;
      try {
        HiUrl.parse('http://exa mple.com/');
      } catch (e) {
        threw = true;
      }
      expect(threw).assertTrue();
    });

    it('parse_rejects_host_with_forbidden_chars', 0, () => {
      let threw: boolean = false;
      try {
        HiUrl.parse('http://exa<mple.com/');
      } catch (e) {
        threw = true;
      }
      expect(threw).assertTrue();
    });

    it('parse_rejects_empty_host', 0, () => {
      let threw: boolean = false;
      try {
        HiUrl.parse('http://:8080/');
      } catch (e) {
        threw = true;
      }
      expect(threw).assertTrue();
    });

    it('parse_accepts_ipv6_with_port', 0, () => {
      const url: HiUrl = HiUrl.parse('http://[::1]:8080/x');
      expect(url.host).assertEqual('::1');
      expect(url.toString()).assertEqual('http://[::1]:8080/x');
      expect(url.port).assertEqual(8080);
      expect(url.encodedPath).assertEqual('/x');
    });

    it('parse_accepts_userinfo', 0, () => {
      const url: HiUrl = HiUrl.parse('http://user:pass@example.com:8080/');
      expect(url.encodedUsername).assertEqual('user');
      expect(url.encodedPassword).assertEqual('pass');
      expect(url.port).assertEqual(8080);
    });

    it('parse_strips_default_port', 0, () => {
      const url: HiUrl = HiUrl.parse('https://example.com:443/a');
      expect(url.port).assertEqual(443);
      expect(url.toString().indexOf(":443/")).assertEqual(-1);
      expect(url.effectivePort).assertEqual(443);
    });

    it('port_setter_rejects_invalid', 0, () => {
      let threw: boolean = false;
      try {
        HiUrl.parse('https://example.com/').newBuilder().port(70000);
      } catch (e) {
        threw = true;
      }
      expect(threw).assertTrue();
    });
  });

  describe('HiUrl component encoding and path resolution', () => {
    it('resolve_dotdot_beyond_root_stays_at_root', 0, () => {
      const base: HiUrl = HiUrl.parse('https://example.com/dir/page');
      const resolved: HiUrl | undefined = base.resolve('../../../up');
      expect(resolved !== undefined).assertTrue();
      expect(resolved !== undefined && resolved.encodedPath).assertEqual('/up');
    });

    it('builder_username_encodes_colon_and_at', 0, () => {
      const url: HiUrl = HiUrl.builder()
        .scheme('http')
        .host('example.com')
        .username('a:b')
        .password('p@ss')
        .encodedPath('/')
        .build();
      const reparsed: HiUrl = HiUrl.parse(url.toString());
      expect(reparsed.username).assertEqual('a:b');
      expect(reparsed.password).assertEqual('p@ss');
    });

    it('builder_fragment_encodes_hash', 0, () => {
      const url: HiUrl = HiUrl.builder()
        .scheme('https')
        .host('example.com')
        .encodedPath('/')
        .fragment('f#g')
        .build();
      const reparsed: HiUrl = HiUrl.parse(url.toString());
      expect(reparsed.fragment).assertEqual('f#g');
    });

    it('canonicalize_preserves_existing_escapes', 0, () => {
      expect(HiUrlCodec.canonicalize('a%26b', [])).assertEqual('a%26b');
      expect(HiUrlCodec.canonicalize('a%2fb', [])).assertEqual('a%2Fb');
      expect(HiUrlCodec.canonicalize('a b', [])).assertEqual('a%20b');
    });

    it('parse_keeps_encoded_ampersand_as_value', 0, () => {
      const url: HiUrl = HiUrl.parse('http://example.com/?a=%26b');
      expect(url.querySize()).assertEqual(1);
      expect(url.queryParameter('a')).assertEqual('&b');
    });
  });
}
