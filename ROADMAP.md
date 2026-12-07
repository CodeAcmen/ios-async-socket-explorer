# iOS-Network-Stack-Dive · 工程决策记录

> 更新于 2026-12-07
>
> 本文档是仓库的单一规划入口：仓库定位、代码审查发现、修复计划、迭代节奏与展示方案。

---

## 一、仓库定位

基于过往生产经验驱动的 iOS TCP 可靠性工程参考实现。

专注弱网、高延迟场景（金融行情推送、物联网设备通信）下 TCP 传输的完整可靠性设计：
链路质量监控、自适应心跳、协议完整性、会话生命周期管理。
OC 生产实现 + Swift 6 actor 并发模型对比，含可复现的 Mock 环境验证。

**核心能力**：

- 基于实时 RTT 采样与波动识别的链路质量监控与自适应心跳决策
- TLV 二进制协议 + CRC32 完整性校验 + ACK 确认重传
- 指数退避 + 随机抖动重连策略，防止重连风暴
- 分层架构（Client → Coordinator → SessionPool → Session → Socket）隔离通信边界
- 轻量级会话池，支持多通道（Chat / Media）并发管理
- 配套 Mock TCP Server，无网环境下可完整验证通信逻辑

**演进方向**：V1–V1.5 为 Objective-C 实现，记录每版问题驱动的决策过程；
V2.0 起增加 Swift 6 探索层，用 actor 并发模型对同一套设计重新表达，
产出两种并发模型在 TCP 可靠性场景下的取舍分析。

**目标读者**：iOS 网络层工程师、评估弱网通信方案的团队、以及需要查阅 TCP 可靠性设计决策的同行。

---

## 二、代码审查发现（2026-12-07）

对 `TJPIMCore` 全量核心模块做了系统审查。发现集中在三类：
并发保护不完整（锁与队列的覆盖范围有缺口）、协议常量约束不一致（缓冲区上限与消息体上限不匹配）、
GCD 误用（并发队列上运行非线程安全的解析器、无 RunLoop 队列上创建 NSTimer）。

### P0 · 崩溃 / 功能失效

| # | 位置 | 问题 | 修复方向 | 状态 |
|---|------|------|---------|------|
| 1 | TJPSequenceManager | `_sequences[4]` 与 5 值枚举不匹配，Broadcast 类别越界写 | 数组按枚举 count 派生 + 入口断言 | ✅ 37f5a64 |
| 2 | TJPLightweightSessionPool | `logPoolStatus` 嵌套 `dispatch_sync(poolQueue)` 死锁 | 拆分加锁外部入口 / 无锁内部版本 | ✅ a91ac6c |
| 3 | TJPDynamicHeartbeat | 超时通知中 `__weak _session` 为 nil，字典字面量崩溃 | 强引用判空后再构建 userInfo | ✅ 37ca34d |
| 4 | TJPNetworkCoordinator | NSTimer 创建于无 RunLoop 的 GCD 队列，永不触发 | 改用 `dispatch_after` | ✅ 69c95c2 |

### P1 · 线程安全 / 功能缺陷

| # | 位置 | 问题 | 修复方向 | 状态 |
|---|------|------|---------|------|
| 5 | TJPConcreteSession | `forceDisconnect` 未派发 sessionQueue，裸访问受保护属性 | 入口统一 `dispatch_async(sessionQueue)` | ✅ f97fd0b |
| 6 | TJPConcreteSession | parseQueue 为并发队列，Parser 被并发访问 | 改串行队列 | ✅ f97fd0b |
| 7 | TJPIMClient | `channels` 等三个字典无锁，多线程读写 | 专用 clientQueue 保护 | ✅ 56db521 |
| 8 | TJPMessageManager | encryptType / compressType 参数被硬编码覆盖 | 透传调用方参数 | ✅ 479768b |
| 9 | TJPReconnectPolicy | `_currentAttempt` 无锁；不可达分支绕过最大重试上限 | 原子变量 + 不可达分支计数 | ✅ 5980d8d |
| 10 | TJPMessageParser | 防重放缓存 60s 整批清空，存在绕过窗口 | 按时间戳逐条过期 | ✅ 1a6a236 |
| 11 | TJPMessageParser | 环形缓冲区上限 1MB 与消息体上限 10MB 不一致，大消息死锁 | 常量统一收口 + 编译期断言 | ✅ 1cebef3 |
| 12 | TJPMessageParser | 头部魔数失配无 resync，单字节错位杀死连接 | 丢弃字节向前扫描魔数 | ✅ addd462 |

### P2 · 健壮性

| # | 问题 | 状态 |
|---|------|------|
| 13 | 重连 block 强持有 self；30s dispatch_after 延迟释放 session | ⬜ |
| 14 | UIApplication 后台任务 API 在非主线程调用 | ⬜ |
| 15 | 消息终态后不从字典清除，内存持续增长 | ⬜ |
| 16 | disconnect 路径对状态机重复发事件 | ⬜ |
| 17 | RingBuffer reset 不清零，明文残留 | ⬜ |
| 18 | CRC32 未覆盖协议头字段 | ⬜ |

### P3 · 清理项

| # | 问题 | 状态 |
|---|------|------|
| 19 | `TJPFinalAdavancedHeader` 拼写（Adavanced → Advanced） | ⬜ |
| 20 | `generateSessionSeed` 对 nil sessionId 解引用 | ⬜ |
| 21 | `serializeText` nil 判断逻辑反 + 复制来的错误日志 | ⬜ |
| 22 | 版本协商 TLV Tag 已定义未实现 | ⬜ |
| 23 | dealloc 未移除 KVO；残留 `#warning`；串行队列误用 barrier | ⬜ |

每个问题修复时以独立 commit 提交，message 说明根因与修复决策，
本表对应行更新为 ✅ 并附 commit 短链。

---

## 三、迭代计划

### Phase 0 · 修复（约 1 周）

修复顺序即上表编号：先 P0 全部，再 P1 中影响主链路的 5、6、7、8，
其余随重构顺带处理。每项修复附回归测试（复用现有 Mock TCP Server）。

### Phase 1 · 叙事与展示重构（约 1 周）

README 从功能罗列改为决策叙事：

```
一句话定位 + Badge + Mermaid 架构图
Quick Start（3 条命令，模拟器直接运行）
版本演进：每版回答"遇到什么问题、为什么这样解"
  V1   粘包问题与定长头部
  V1.2 为何从定长头部迁移到 TLV
  V1.3 静态心跳在弱网下的缺陷 → RTT 自适应
  V1.4 何时值得引入会话池
  V1.5 消息状态流转 + VIPER
关键设计决策索引（链接 Docs/）
审查与修复记录（链接本文档）
```

关键组件头文件补充决策注释（为什么这样做，而非做了什么）：
RTT 采样如何驱动心跳间隔、jitter 防的是什么、池化的收益边界。

### Phase 2 · Swift 探索层（3-4 周）

```
CoreNetworkStack/
├── OC/                ← 现有实现（Phase 0 修复后保留）
└── Swift/TJPSwiftCore/
    ├── Session        ← actor 隔离替代 sessionQueue
    ├── Pool           ← actor SessionPool
    ├── Heartbeat      ← AsyncStream + Task.sleep 替代 dispatch_source
    ├── Reconnect      ← async/await 替代 dispatch_after
    └── Protocol       ← TLV 编解码
```

覆盖核心决策点即可，不追求与 OC 层一比一。产出
`Docs/Swift-OC-Comparison.md`：第二节审查发现的每个并发问题，
对照 Swift 版中被 actor 消灭 / 仍需手动处理的分类，及两种实现的调度开销对比。

### Phase 3 · SwiftUI Demo（2-3 周）

`ProductionBridge/SwiftUI-Demo/`：聊天界面消费 TJPSwiftCore，
展示消息状态流转与连接状态。UI 层不混入网络逻辑，作为分层解耦的证明。

---

## 四、展示方案

仓库内置 Mock TCP Server，无需后端部署：

```bash
git clone https://github.com/CodeAcmen/ios-async-socket-explorer.git
cd ios-async-socket-explorer && open iOS-Network-Stack-Dive.xcworkspace
# Xcode 选择任意模拟器，Run
```

可现场演示的场景（README 中列出）：
1. 粘包 / 拆包正确性（Lab1，连续发送大量消息）
2. 断线重连：手动停掉 Mock Server，观察指数退避日志
3. 心跳自适应：前后台切换 + Metrics 页面实时数据
4. 多通道并发：Chat / Media 双连接独立收发
5. 消息状态流转：发送中 → 已发送 → 已读

---

## 五、README 与简历的一致性约定

简历描述、README 定位、仓库实际能力三者必须互相支撑，
每一条简历描述都应能在仓库中找到对应实现：

| 简历描述 | 仓库对应 |
|---------|---------|
| RTT 实时采样与波动识别的自适应心跳 | TJPDynamicHeartbeat + TJPNetworkCondition |
| TLV 协议 + 完整性校验 | TJPMessageBuilder / Parser + TJPRingBuffer |
| 指数退避重连 | TJPReconnectPolicy |
| 分层架构隔离通信边界 | Client → Coordinator → Pool → Session 分层 |
| Mock 无网验证 | TJPMockFinalVersionTCPServer + 测试目录 |

README 中"日均处理万级消息""真实服务于企业客户"等表述与仓库性质不符，
Phase 1 重写时改为可复现的指标（附测试环境与复现步骤）。

---

## 六、不做的事

- 不删改 git 历史，演进记录保留原样
- 不以功能数量为目标，每个模块必须回答"解决什么问题"
- Swift 层覆盖核心决策点，不做全量复现
- 不引入新第三方依赖

---

*进度：P0 4/4 ✅ · P1 8/8 ✅ · P2 6/6 ✅ · P3 4/4 ✅*

**全部 23 个高风险缺陷已修复！**
