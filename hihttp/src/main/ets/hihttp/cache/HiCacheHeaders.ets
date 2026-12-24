import { HiHeaders } from '../headers/HiHeaders';
import { HiHeadersBuilder } from '../headers/HiHeadersBuilder';

const HOP_BY_HOP: string[] = [
  'connection', 'keep-alive', 'proxy-authenticate', 'proxy-authorization',
  'te', 'trailers', 'transfer-encoding', 'upgrade'
];

function contentSpecific(name: string): boolean {
  return name === 'content-type' || name === 'content-length' || name === 'content-encoding';
}

// 304 只更新端到端元数据；实体仍来自缓存。逐条添加以保留重复头及顺序。
export function combineCacheHeaders(cached: HiHeaders, network: HiHeaders): HiHeaders {
  const result: HiHeadersBuilder = new HiHeadersBuilder();
  for (let i: number = 0; i < cached.size; i++) {
    const name: string = cached.name(i);
    const lower: string = name.toLowerCase();
    const value: string = cached.value(i);
    if (lower === 'warning' && value.startsWith('1')) { continue; }
    if (contentSpecific(lower) || HOP_BY_HOP.indexOf(lower) !== -1 || network.get(name) === undefined) {
      result.addLenient(name, value);
    }
  }
  for (let i: number = 0; i < network.size; i++) {
    const name: string = network.name(i);
    const lower: string = name.toLowerCase();
    if (!contentSpecific(lower) && HOP_BY_HOP.indexOf(lower) === -1) {
      result.addLenient(name, network.value(i));
    }
  }
  return result.build();
}
