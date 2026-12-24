// 连接数控制（对齐 rcp SessionConfiguration.connectionConfiguration）：
// maxConnectionsPerHost 限制单主机并发 TCP 连接数（rcp 默认 6），
// maxConnectionsInTotal 限制会话总并发 TCP 连接数（rcp 默认 64）。
// 通过 HiHttpClientBuilder.connectionPool() 注入，作用于客户端创建的 rcp 会话。
// 注意：连接的建立、复用与空闲回收由 rcp 内部管理，本类不做连接对象管理。
export class HiConnectionPool {
  private readonly maxConnectionsPerHost_: number;
  private readonly maxConnectionsTotal_: number;

  constructor(maxConnectionsPerHost: number = 6, maxConnectionsTotal: number = 64) {
    if (maxConnectionsPerHost < 1) {
      throw new Error('maxConnectionsPerHost < 1: ' + maxConnectionsPerHost);
    }
    if (maxConnectionsTotal < maxConnectionsPerHost) {
      throw new Error('maxConnectionsTotal < maxConnectionsPerHost: ' + maxConnectionsTotal);
    }
    this.maxConnectionsPerHost_ = maxConnectionsPerHost;
    this.maxConnectionsTotal_ = maxConnectionsTotal;
  }

  get maxConnectionsPerHost(): number {
    return this.maxConnectionsPerHost_;
  }

  get maxConnectionsTotal(): number {
    return this.maxConnectionsTotal_;
  }
}
