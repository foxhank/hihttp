export enum HiProtocol {
  HTTP_1_0 = 'http/1.0',
  HTTP_1_1 = 'http/1.1',
  SPDY_3 = 'spdy/3.1',
  HTTP_2 = 'h2',
  H2_PRIOR_KNOWLEDGE = 'h2_prior_knowledge',
  QUIC = 'quic',
  HTTP_3 = 'h3',
}

export class HiProtocolHelper {
  static get(protocol: string): HiProtocol {
    if (protocol === 'http/1.0') { return HiProtocol.HTTP_1_0; }
    if (protocol === 'http/1.1') { return HiProtocol.HTTP_1_1; }
    if (protocol === 'spdy/3.1') { return HiProtocol.SPDY_3; }
    if (protocol === 'h2') { return HiProtocol.HTTP_2; }
    if (protocol === 'h2_prior_knowledge') { return HiProtocol.H2_PRIOR_KNOWLEDGE; }
    if (protocol === 'quic') { return HiProtocol.QUIC; }
    if (protocol.startsWith('h3')) { return HiProtocol.HTTP_3; }
    throw new Error('Unexpected protocol: ' + protocol);
  }

  // 状态行展示用的大写形式（HiProtocol 枚举值保持 OkHttp 的小写 wire 形式）
  static display(protocol: HiProtocol): string {
    if (protocol === HiProtocol.HTTP_1_0) { return 'HTTP/1.0'; }
    if (protocol === HiProtocol.HTTP_1_1) { return 'HTTP/1.1'; }
    if (protocol === HiProtocol.HTTP_2) { return 'HTTP/2'; }
    if (protocol === HiProtocol.H2_PRIOR_KNOWLEDGE) { return 'h2_prior_knowledge'; }
    if (protocol === HiProtocol.QUIC) { return 'quic'; }
    return protocol === HiProtocol.SPDY_3 ? 'spdy/3.1' : 'HTTP/3';
  }
}
