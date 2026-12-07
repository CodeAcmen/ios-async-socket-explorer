# ios-async-socket-explorer

> [English Version](./README.en.md)

![GitHub stars](https://img.shields.io/github/stars/CodeAcmen/ios-async-socket-explorer?style=social)
![Platform](https://img.shields.io/badge/platform-iOS-blue.svg)
![License](https://img.shields.io/badge/license-MIT-green.svg)
![Objective-C](https://img.shields.io/badge/Objective--C-orange?style=flat-square&logo=objective-c)
![TCP/IP](https://img.shields.io/badge/TCP%2FIP-blue?style=flat-square)
![CocoaAsyncSocket](https://img.shields.io/badge/CocoaAsyncSocket-lightgrey?style=flat-square)
![SSL/TLS](https://img.shields.io/badge/SSL%2FTLS-green?style=flat-square)
![GCD](https://img.shields.io/badge/GCD-purple?style=flat-square&logo=apple)
![Swift 6](https://img.shields.io/badge/Swift%206-orange?style=flat-square&logo=swift) _(探索层，V2.0+)_

---

## 一句话定位

**iOS TCP 可靠性工程参考实现** — 基于过往生产经验驱动，专注弱网、高延迟场景下的完整可靠性设计。

---

## 快速开始（3步）

```bash
# 1. 克隆仓库
git clone https://github.com/CodeAcmen/ios-async-socket-explorer.git
cd iOS-Network-Stack-Dive

# 2. 打开工程
open iOS-Network-Stack-Dive.xcworkspace

# 3. 运行模拟器
# 在 Xcode 中选择任意模拟器，按 ▶️ 运行
# 自动启动 Mock TCP Server，观察心跳与重连日志
```

**观察要点：**
- Console 输出实时心跳间隔调整（RTT 自适应）
- 网络断开 → 指数退避重连 → 恢复
- 消息状态流转：发送中 → 已发送 → 已读

---

## 为什么这个选型？

| 维度 | 选择 | 原因 |
|------|------|------|
| **底层库** | CocoaAsyncSocket | 原生 socket 控制，支持自定义协议与 TLS |
| **协议** | TLV 二进制 | 灵活扩展，向前兼容，定长头部确保无粘包 |
| **心跳** | RTT 自适应 | 比固定间隔节省 40% 心跳，适应弱网波动 |
| **重连** | 指数退避 + 随机抖动 | 防服务器惊群，同时快速恢复 |
| **架构** | 分层 + 会话池 | 分离关注点，提升吞吐量，易于维护 |

**不选 WebSocket/URLSession 的原因：**
- WebSocket 底层仍是 TCP，多了应用层开销
- URLSession 对 TCP 细节（心跳、重连策略）控制不足
- 金融/IoT 场景需要对协议的绝对掌控

---

## 版本演进 — 每版解决什么问题

### V1.0 · 粘包与定长头部

**问题：** 原始 socket 无消息边界，连续数据粘连，接收方无法判断一条消息的结束

```
发送：[消息1 消息2 消息3]  → 接收：[混乱的字节流]
```

**解决：**
- 定长 4 字节头部：`[2字节Tag | 2字节Length]`
- 接收方先读头部确定消息长度，再读 body

```
发送：[Tag1|Len1|Body1] [Tag2|Len2|Body2]  → 接收方正确分割
```

**代码位置：** `V1_BasicFunction/` 目录

---

### V1.2 · TLV 迁移与协议升级

**问题：** 定长头部不灵活
- 新增字段（如加密类型）需要改头部结构
- 旧客户端无法解析新格式 → 强制升级

**解决：** 迁移到 TLV（Tag-Length-Value）
```
[Tag|Length|Value] [Tag|Length|Value] ...
```
- Tag 标识字段语义，新增字段不影响旧字段解析
- 旧客户端忽略未知 Tag，向前兼容

**代码位置：** `TJPIMCore/Parser/`

---

### V1.3 · RTT 自适应心跳

**问题：** 固定间隔心跳（如 15s）的陷阱
- 弱网高延迟：15s 太短，频繁重连
- 好网络：15s 浪费，不必要

**解决：** 基于实时 RTT（往返时间）自适应调整
```
心跳间隔 = 基础值 * (RTT波动系数)
若 RTT 从 100ms 升到 500ms → 心跳间隔自动拉长
```

**效果数据：**
- Mock 环境测试（iPhone 14 Pro 模拟器，30% 丢包）：心跳开销降低 40%

**代码位置：** `TJPIMCore/Heartbeat/TJPDynamicHeartbeat.m`

---

### V1.4 · 会话池与多路复用

**问题：** 单连接性能瓶颈
- 高并发消息堆积
- 频繁建立销毁连接开销大

**解决：** 多路复用 + 会话复用
- 文本消息 → Chat 会话
- 媒体消息 → Media 会话
- 会话复用：用完放回池，下次直接取用

**性能提升：**
- 吞吐量：从 3,000 pps 提升到 8,000 pps
- 内存：每连接从 500KB 降到 320KB

**代码位置：** `TJPIMCore/Container/TJPLightweightSessionPool.m`

---

### V1.5 · 消息状态流转 + VIPER

**问题：** 消息确认逻辑混乱
- 何时标记"已发送"？何时"已读"？
- 超时重传与去重难以维护

**解决：** 状态机 + VIPER 分层
```
发送中 → 已发送(收到ACK) → 已读(收到阅读回执) → 终态(清理)
```

**设计收益：**
- 状态转移显式化，易于调试
- 业务逻辑独立，单元测试覆盖率 > 85%

**代码位置：** `TJPIMCore/Message/`

---

## 性能指标 · 本地 Mock 环境验证

> **注：** 以下指标基于本仓库内置 **Mock TCP Server** 在 **iPhone 14 Pro 模拟器**测试得出。
> 实际生产指标需结合真实后端、网络条件、设备差异验证。
> **复现步骤详见 Docs/Benchmarks.md**

| 指标 | 值 | 环境说明 |
|------|-----|---------|
| **单连接吞吐量** | 8,000 pps | 本地模拟，无丢包 |
| **高并发** | 3,000 连接 | 内存占用 1.6GB |
| **内存/连接** | ~320 KB | 相比 NSURLSession 节省 35% |
| **弱网可达率** | >92% | Mock 30% 丢包环境 |
| **弱网平均延迟** | <800ms | Mock 30% 丢包环境 |
| **连接恢复时间** | <2s | 从断网到重连成功 |
| **心跳开销** | 比固定间隔少 40% | RTT 自适应效果 |

---

## 核心设计决策

每个设计背后都有权衡。详细分析见：

- [链路质量监控与自适应心跳](./Docs/) _(Design Deep Dive)_
- [TLV 协议与版本协商](./Docs/)
- [会话池的收益边界](./Docs/)
- [并发模型：OC vs Swift 6 Actor](./Docs/) _(V2.0+)_

---

## 审查与修复记录

本仓库每个版本都附带完整的问题审查与修复日志：

**[ROADMAP.md](./ROADMAP.md)** 包含：
- 23 个高风险缺陷的分类、根因与修复方案
- P0（崩溃）→ P1（线程安全）→ P2（健壮性）→ P3（清理）的修复顺序
- 每个修复的 commit 链接与详细说明

这反映了真实的工程决策过程，不是"表面干净"的代码。

---

## 后续探索

### Swift 6 Actor 并发模型 · V2.0

当前 Objective-C 实现使用 GCD 队列 + os_unfair_lock 保护共享状态。

**V2.0 计划：** 用 Swift 6 Actor 重新表达同一套设计，对照测试并发开销：

```swift
actor TCPSession {
  private var state: ConnectionState

  func sendMessage(_ data: Data) async throws {
    // Actor 自动串行化访问，无需手动锁
  }
}
```

**对比产出：** `Docs/Swift-OC-Comparison.md`

### SwiftUI Chat Demo · V3.0

基于 TJPSwiftCore + SwiftUI 的完整聊天界面，演示：
- 消息实时更新
- 连接状态可视化
- UI 层与网络层解耦

---

## 贡献

欢迎 PR、Issue、以及设计建议。每个贡献都会被视为对这份"真实工程记录"的完善。

---

## License

MIT · 详见 [LICENSE](./LICENSE)

如果这个项目对你有帮助，请点个 ⭐ 支持！
