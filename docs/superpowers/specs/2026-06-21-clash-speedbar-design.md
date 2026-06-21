# Clash Speedbar 设计文档

## 一句话目标

做一个独立 macOS 菜单栏 App，自动读取 Clash Verge Rev 配置，定时检测 `🚀 节点选择` 当前节点的延迟，并在菜单栏显示为 `节点简称 延迟ms`。

## 已确认决策

| 项 | 决策 |
|---|---|
| 产品形态 | 独立 macOS 菜单栏 App |
| 技术路线 | Swift Package + AppKit |
| 目标系统 | macOS，本机已有 Swift 命令行工具，不依赖完整 Xcode 工程 |
| Clash 客户端 | Clash Verge Rev |
| 配置来源 | 自动读取 Clash Verge Rev 的本地配置 |
| 默认代理组 | `🚀 节点选择` |
| 展示内容 | 节点简称 + 延迟 |
| 延迟单位 | 保留，紧凑写法：`86ms` |
| 状态表达 | 不显示状态点，只改变文字颜色 |
| 第一版点击菜单 | `Refresh Now`、`Quit` |

## 第一版范围

### 包含

| 功能 | 说明 |
|---|---|
| 自动发现配置 | 读取 `~/Library/Application Support/io.github.clash-verge-rev.clash-verge-rev/config.yaml` |
| 读取控制信息 | 从配置中读取 `external-controller` 和 `secret` |
| 查询当前节点 | 读取 `🚀 节点选择` 代理组当前选中的节点 |
| 测延迟 | 调用 Clash REST API 的 `/proxies/:name/delay` |
| 菜单栏显示 | 显示类似 `JP 86ms` 的文字 |
| 手动刷新 | 点击菜单中的 `Refresh Now` 立即测一次 |
| 退出 | 点击菜单中的 `Quit` 退出 App |

### 不包含

| 功能 | 原因 |
|---|---|
| 设置面板 | 第一版先把核心链路跑通 |
| 自定义代理组 | 第一版固定 `🚀 节点选择`，后续再扩展 |
| 自定义测速 URL | 第一版固定使用稳定 URL |
| 自动切换最快节点 | 当前目标是“显示当前节点延迟”，不是改变 Clash 状态 |
| 流量速度显示 | 用户已选择延迟模式 |

## 用户可见行为

| 状态 | 菜单栏示例 | 颜色 |
|---|---|---|
| 快 | `JP 86ms` | 绿色 |
| 一般 | `JP 182ms` | 橙色 |
| 慢 | `JP 420ms` | 红色 |
| 超时 | `JP timeout` | 红色 |
| 未连接 | `Clash off` | 红色 |
| 配置缺失 | `No config` | 红色 |

颜色阈值先采用：

| 延迟 | 状态 |
|---:|---|
| `< 150ms` | 快 |
| `150ms - 299ms` | 一般 |
| `>= 300ms` | 慢 |

## 节点简称规则

第一版用简单、可预测的规则，不引入复杂解析：

1. 优先从节点名中提取常见地区前缀，例如 `HK`、`JP`、`US`、`SG`、`TW`、`KR`。
2. 如果没有匹配到地区前缀，则取节点名前 6 个可见字符。
3. 菜单栏最终文本控制在短字符串，例如 `JP 86ms`。

## 架构

```mermaid
flowchart LR
  A["MenuBarApp<br/>AppKit 状态栏"] --> B["RefreshScheduler<br/>定时刷新"]
  B --> C["ClashConfigReader<br/>读取本地配置"]
  C --> D["ClashClient<br/>调用 Clash API"]
  D --> E["StatusFormatter<br/>格式和颜色"]
  E --> A
```

## 模块职责

| 模块 | 职责 | 可单独测试 |
|---|---|---|
| `ClashConfigReader` | 读取 YAML 配置，解析控制地址和 secret | 是 |
| `ClashClient` | 调用 Clash REST API，读取代理组和测延迟 | 是 |
| `StatusFormatter` | 生成菜单栏文字和状态颜色 | 是 |
| `RefreshScheduler` | 控制启动刷新、定时刷新、手动刷新 | 是 |
| `MenuBarApp` | 创建 macOS 菜单栏项和菜单 | 少量手动验证 |

## 数据流

1. App 启动后读取 Clash Verge Rev 配置。
2. 从配置得到控制地址，例如 `http://127.0.0.1:9097`，以及 secret。
3. 调用 `GET /proxies/🚀 节点选择`，获取当前选中的节点名。
4. 调用 `GET /proxies/:name/delay?timeout=5000&url=https://www.gstatic.com/generate_204`。
5. 把节点名和延迟交给 `StatusFormatter`。
6. 更新菜单栏文字和颜色。
7. 每 10 秒重复一次；用户点击 `Refresh Now` 时立即重复一次。

## Clash API

第一版使用 Clash REST API：

| 用途 | 接口 |
|---|---|
| 读取代理组 | `GET /proxies/:name` |
| 测单个代理延迟 | `GET /proxies/:name/delay` |

如果配置里有 `secret`，请求头使用：

```text
Authorization: Bearer <secret>
```

## 错误处理

| 场景 | 菜单栏显示 | 处理 |
|---|---|---|
| 配置文件不存在 | `No config` | 不崩溃，下次刷新重试 |
| `external-controller` 缺失 | `No API` | 不崩溃，下次刷新重试 |
| Clash 未运行 | `Clash off` | 不崩溃，下次刷新重试 |
| secret 错误 | `Auth error` | 不打印 secret |
| 代理组不存在 | `No group` | 不自动猜其它代理组 |
| 节点测速超时 | `JP timeout` | 保留节点简称，状态红色 |

## 测试标准

开发时先写测试再写实现。

| 行为 | 测试方式 |
|---|---|
| 解析 `external-controller` 和 `secret` | 单元测试，输入 YAML 字符串 |
| 没有 secret 时也能构造请求 | 单元测试 |
| 代理组名 URL encode 正确 | 单元测试 |
| 节点简称提取正确 | 单元测试 |
| 延迟阈值映射颜色正确 | 单元测试 |
| API 错误转成菜单栏状态 | 单元测试 |
| App 能启动并显示菜单栏项 | 本机手动验证 |

## 实现验收

第一阶段完成时，需要满足：

1. `swift test` 全绿。
2. 本机能启动 App。
3. Clash Verge Rev 正在运行时，菜单栏能显示类似 `JP 86ms`。
4. 停止 Clash Verge Rev 后，菜单栏显示 `Clash off`，App 不崩溃。
5. 本阶段形成独立 commit。

## 参考来源

- Clash REST API 文档：`https://clash.gitbook.io/doc/restful-api/proxies`
- Clash Verge Rev 项目说明：`https://github.com/clash-verge-rev/clash-verge-rev`
