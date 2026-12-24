import { connection } from '@kit.NetworkKit';
import { rcp } from '@kit.RemoteCommunicationKit';

// 域名解析接口（对齐 OkHttp Dns）：实现方按主机名返回 IPv4/IPv6 地址列表。
// 通过 HiHttpClientBuilder.dns() 注入后，桥接为 rcp 的 DynamicDnsRule——
// rcp 将优先使用函数返回的地址建立连接；返回空数组视为解析失败（OkHttp 同语义）。
export interface HiDns {
  lookup(hostname: string): string[];
}

// 系统默认解析：不注入任何 rcp DNS 规则，由 rcp 按系统 DNS 自行解析。
// 独立 lookup 调用真实系统解析器。平台 API 为异步；RCP 自定义 DNS 回调仍为同步。
export class HiDnsSystem {
  private constructor() {
  }

  static readonly INSTANCE: HiDnsSystem = new HiDnsSystem();

  async lookup(hostname: string): Promise<string[]> {
    if (hostname.length === 0) { throw new Error('hostname is empty'); }
    const addresses: connection.NetAddress[] = await connection.getAddressesByName(hostname);
    const result: string[] = addresses.map((entry: connection.NetAddress): string => entry.address);
    if (result.length === 0) { throw new Error('No addresses for ' + hostname); }
    return result;
  }
}

export class HiDnsBridge {
  private constructor() {
  }

  // HiDns -> rcp DnsConfiguration 桥接。rcp 的 DynamicDnsRule 带 host/port，
  // hihttp 的 lookup 仅关心主机名（OkHttp 同签名）
  static toRcpDnsConfiguration(dns: HiDns): rcp.DnsConfiguration {
    const rule: rcp.DynamicDnsRule = (host: string, _port: number): rcp.IpAddress[] => {
      return dns.lookup(host);
    };
    const config: rcp.DnsConfiguration = { dnsRules: rule };
    return config;
  }
}
