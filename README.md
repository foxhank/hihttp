# HiHttp SDK

OpenHarmonyOS下的HTTP SDK。定位类似于`okhttp`，具备原生网络api不具备的cookie管理等功能。

## 功能

- 请求/响应抽象、拦截器链、内存与磁盘缓存、Cookie 管理（含持久化）、WebSocket
- 底层传输基于 Remote Communication Kit（RCP）
- HTTP 代理与凭据、SHA-256 公钥证书固定、TLS 版本范围策略
- 增量上传源与分块下载目标
- 事件监听与日志拦截器

## 安装使用

要求：HarmonyOS 6.1.0（API 23）及以上，设备支持 RCP；应用需在 `module.json5` 中声明 `ohos.permission.INTERNET`。

发布到 OHPM 中心仓后，在消费模块目录执行：

```sh
ohpm install hihttp@1.0.0
```

或使用本地 HAR 文件依赖（消费模块 `oh-package.json5`）：

```json5
"dependencies": {
  "hihttp": "file:libs/hihttp.har"
}
```

使用示例与许可证说明见 [hihttp/README.md](./hihttp/README.md)。

## 从源代码构建

依赖 DevEco Studio Command Line Tools：

```sh
# 安装依赖
./ohpm.bat install
# 编译
./hvigorw.bat assembleHar -p buildMode=release
```

产物：`hihttp/build/default/outputs/default/hihttp.har`。

单元测试（Hypium）：

```sh
./hvigorw.bat --mode module -p module=hihttp@default test
```
