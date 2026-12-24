# HiHttp

HarmonyOS 的 ArkTS HTTP 客户端，提供请求构造、拦截器、缓存、Cookie 和 WebSocket API。底层 HTTP 传输使用 Remote Communication Kit（RCP）。API 参考 OkHttp 设计，不保证所有行为相同。

## 安装

发布到 OHPM 中心仓后，在消费模块目录执行：

```sh
ohpm install hihttp@1.0.0
```

## 发起请求

应用需要在其 `module.json5` 的 `module.requestPermissions` 中声明 `ohos.permission.INTERNET`。目标设备须支持 RCP。本项目使用 HarmonyOS 6.1.0（API 23）SDK 构建。

```typescript
import { HiHttpClient, HiRequest } from 'hihttp';

async function getText(client: HiHttpClient, url: string): Promise<string> {
  const request = HiRequest.builder().urlString(url).get().build();
  const response = await client.newCall(request).execute();
  try {
    return response.body.string();
  } finally {
    response.close();
  }
}
```

使用 `new HiHttpClientBuilder().build()` 创建可复用的客户端（从 `hihttp` 导入 `HiHttpClientBuilder`），不再使用时调用 `client.close()`。

## 许可证与第三方数据

HiHttp：Copyright 2026 foxhank，采用 Apache License 2.0；许可证全文见包内 `LICENSE`。

`HiPublicSuffixData.ets` 包含从 Mozilla 项目的 [Public Suffix List](https://publicsuffix.org/list/public_suffix_list.dat) 生成的数据。该数据采用 [Mozilla Public License 2.0](https://mozilla.org/MPL/2.0/)；[上游源码](https://github.com/publicsuffix/list)。
