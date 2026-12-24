import { HiRequest } from '../request/HiRequest';
import { HiResponse } from '../response/HiResponse';
import { HiCacheStrategy } from './HiCacheStrategy';

// 缓存存储抽象：HiCache（内存）与 HiDiskCache（磁盘）的公共接口，
// HiHttpClient.cache() 接受任一实现。
// IO 操作一律异步：拦截器链运行在 UI 线程微任务中，磁盘读写不可阻塞
export interface HiCacheStore {
  put(key: string, request: HiRequest, response: HiResponse): Promise<HiResponse>;
  get(key: string): Promise<HiResponse | undefined>;
  remove(key: string): Promise<void>;
  update(key: string, networkResponse: HiResponse, cachedResponse: HiResponse): Promise<HiResponse>;
  // 字节数（对齐 OkHttp Cache.size 语义）；统计类为纯内存计数，保持同步
  size(): number;
  entryCount(): number;
  maxSize(): number;
  clear(): Promise<void>;
  close(): void;
  isClosed(): boolean;
  requestCount(): number;
  networkCount(): number;
  hitCount(): number;
  writeSuccessCount(): number;
  writeAbortCount(): number;
  trackResponse(strategy: HiCacheStrategy): void;
  trackConditionalCacheHit(): void;
}
