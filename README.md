# ios-async-socket-explorer
> [English Version (简要英文版入口) → Click here](./README.en.md)

![GitHub stars](https://img.shields.io/github/stars/CodeAcmen/ios-async-socket-explorer?style=social)
![Platform](https://img.shields.io/badge/platform-iOS-blue.svg)
![License](https://img.shields.io/badge/license-MIT-green.svg)

> 高性能 iOS TCP 通信治理工程实践 —— 解决复杂异步环境下的协议确定性与稳定性。

## 🛠️ 技术栈

![Objective-C](https://img.shields.io/badge/Objective--C-orange?style=flat-square&logo=objective-c)
![TCP/IP](https://img.shields.io/badge/TCP%2FIP-blue?style=flat-square&logo=internetexplorer)
![CocoaAsyncSocket](https://img.shields.io/badge/CocoaAsyncSocket-lightgrey?style=flat-square)
![SSL/TLS](https://img.shields.io/badge/SSL%2FTLS-green?style=flat-square&logo=openssl)
![Typhoon](https://img.shields.io/badge/Typhoon-red?style=flat-square)
![GCD](https://img.shields.io/badge/GCD-purple?style=flat-square&logo=apple)

## 概述

> **定位声明（2026-12 修订，全文重写排入 Phase 1）：**
> 本仓库是基于过往生产经验驱动的 iOS **TCP 可靠性工程**参考实现，
> 专注弱网、高延迟场景（金融行情推送、物联网设备通信）下 TCP 传输的完整可靠性设计。
> OC 实现记录问题驱动的演进决策，V2.0 起增加 Swift 6 actor 并发模型对比。
> 详见 [ROADMAP.md](./ROADMAP.md)。
>
> 以下旧版概述中"日均处理万级消息 / 真实服务于企业客户 / 生产验证"等表述
> 与开源仓库性质不符，将在 Phase 1 README 重写时统一替换为可复现指标。

`ios-async-socket-explorer` 是一套基于 CocoaAsyncSocket 封装的通信框架（旧版描述，见上方修订说明），源自企业级 IM 项目实践，致力于提升 iOS 在弱网、高并发场景下的 TCP 通信稳定性、可维护性和扩展能力。

**主要特性:**
-  支持 **单连接 8000+ PPS（Mock 环境峰值，测试方法待补）** 的协议解析
-  实现 **TLV二进制协议 + CRC32校验 + ACK确认机制**
-  搭载 **RTT自适应心跳**、**指数退避重连**，支持复杂弱网环境
-  **VIPER分层架构**，核心模块单元测试覆盖
-  丰富的**监控指标和全链路追踪**，确保系统可观测性

## 为什么选型 CocoaAsyncSocket？

尽管 iOS 生态已有多种通信方案（如 Starscream、NSURLSession WebSocket 等），但：

| 选型因素 | 原因 |
|----------|------|
| 高并发 + 底层控制 | CocoaAsyncSocket 支持底层 socket 原生封装，适合定制协议 |
| 企业部署场景 | 兼容 TLS、Socket KeepAlive、链路监控等安全与连接策略 |
| 可控性强 | 相比 WebSocket，更灵活地实现连接复用、消息确认、重传策略 |
| 跨项目适配 | Objective-C 封装 + Swift 调用，适配多技术栈客户端项目 |

---

## 🚀 快速开始
**Objective-C 接入示例**

```Objc
// 0. 在AppDelegate中添加
[TJPMessageFactory load];

// 1. 初始化客户端
TJPIMClient *client = [TJPIMClient shared];
//可以进行相关client设置 client最好为成员变量 防止提前释放问题

// 2. 建立不同类型的连接
[client connectToHost:@"media.example.com" port:8080 forType:TJPSessionTypeChat];
[client connectToHost:@"media.example.com" port:8081 forType:TJPSessionTypeMedia]

// 3. 创建不同类型消息
TJPTextMessage *textMsg = [[TJPTextMessage alloc] initWithText:@"Hello World!!!!!"];
// 4.1 发送消息 - 手动指定会话
[client sendMessage:textMsg throughType:TJPSessionTypeChat];

// 4.2 发送消息 - 自动路由
TJPMediaMessage *mediaMsg = [[TJPMediaMessage alloc] initWithMediaId:@"12345"];
[client sendMessageWithAutoRoute:mediaMsg]; // 自动路由到媒体会话
```

**Swift 接入示例**

```Swift
// 0. 在AppDelegate中添加
TJPMessageFactory.load

// 1. 初始化客户端
let client = TJPIMClient.shared
// 可以进行相关client设置 client最好为成员变量 防止提前释放问题

// 2. 建立不同类型的连接
client.connect(toHost: "media.example.com", port: 8080, for: .chat)
client.connect(toHost: "media.example.com", port: 8081, for: .media)

// 3. 创建不同类型消息
let textMsg = TJPTextMessage(text: "Hello World!!!!!")
// 4.1 发送消息 - 手动指定会话
client.sendMessage(textMsg, through: .chat)

// 4.2 发送消息 - 自动路由
let mediaMsg = TJPMediaMessage(mediaId: "12345")
client.sendMessageWithAutoRoute(mediaMsg) // 自动路由到媒体会话
```

## 核心功能
**按需使用**，快速定位需求

| 功能类别 | 核心特性 | 应用场景 |
| -------------|----------------------- | --------------------|
| **网络通信核心** | 内置心跳保活、断线重连、ACK确认机制 | 即时通讯、IoT设备管理 |
| **二进制协议设计** | 自定义TLV结构协议、CRC32校验、高效压缩 | 高吞吐、低延迟场景 |
| **高并发优化** | 多路复用连接池、GCD优化、零拷贝传输 | 实时数据同步 |
| **现代企业级架构** | VIPER分层架构、注入式解耦框架（Typhoon）、IM防腐层设计 | 大型项目长期维护 |
| **弱网优化** | ACK确认机制、指数退避重传、自适应动态心跳 | 移动网络环境通信 |

## 性能指标

> **注**：以下指标基于 Mock TCP Server 在本地测试环境（iPhone 14 Pro 模拟器）得出，
> 供参考设计时参考，实际生产指标需结合真实后端与网络条件验证。
> 测试复现步骤将在 Phase 1 补充到 Docs/ 目录。

- **高并发能力**: 单机模拟峰值 3000 并发连接（内存占用 1.6GB，约 320KB/连接）
- **消息吞吐量**: 单连接峰值 8,000 pps (约 6.4 Mbps)
- **线程效率**: 多线程切换耗时占比 < 3%，GCD 优化调度
- **弱网表现**: Mock 30% 丢包环境下消息可达率 >92%，平均延迟 <800ms
- **响应速度**: 网络恢复后连接重建平均耗时 <2 秒
- **资源占用**: 相比 NSURLSession 方案，内存占用减少 35%，CPU 使用降低 28%

## 🔥 技术亮点

<details>
<summary><b>查看技术实现细节</b></summary>

### 高性能通信会话
- **连接复用能力**：TLS支持 + 单会话支持复用30+次
- **协议解析**：定长头部 + TLV协议 + CRC32校验
- **健壮机制**：指数退避重连 + 心跳保活（15s间隔/30s超时）
- **线程安全**：串行队列 + 无锁数据结构，支持高并发访问
- **智能重传机制**：ACK确认重试 + 随机抖动防惊群

### 企业级多路复用架构
**轻量级会话池设计** - 资源利用率提升80%+
- **智能调度**：基于负载的会话分配 + 故障自动隔离
- **动态扩容**：按需创建会话 + 智能清理(30s周期)
- **全局监控**：实时统计命中率、连接数、网络质量
- **容错设计**：网络抖动处理 + 优雅降级机制

### 完整TCP状态机实现
通过实现完整的TCP状态机，掌握TCP协议的核心机制：
- **三次握手**：建立可靠连接
- **快速重传**：提高数据传输效率
- **流量控制**：滑动窗口机制，接收方控制发送速率
- **超时重传机制**：确保数据传输可靠性
</details>


## 通信架构设计
通信系统架构
```
+-------------------------------------------------------+
|                      应用层                            |
|            使用统一API进行网络通信管理                    |
+-------------------------------------------------------+
                          |
                          v
+-------------------------------------------------------+
|                   TJPIMClient                         |
|     (门面模式: 高级API + 路由管理 + 多通道协调)             |
|  • 消息路由 (文本→聊天会话, 媒体→媒体会话)                 |
|  • 通道管理 (支持多种会话类型)                            |
+-------------------------------------------------------+
                          |
                          v
+-------------------------------------------------------+
|               TJPNetworkCoordinator                   |
|          (网络协调器: 全局网络状态 + 会话生命周期管理)        |
|  • 会话代理管理                                         |
|  • 重连策略协调                                         |
+-------------------------------------------------------+
                         |
                         v
+-------------------------------------------------------+
|            TJPLightweightSessionPool                  |
|        (会话池: 对象复用 + 生命周期管理 + 性能优化)          |
|  • 健康检查 (自动清理无效会话)                            |
|  • 预热机制 (提前创建常用会话)                            |
+-------------------------------------------------------+
                          |
                          v
+-------------------------------------------------------+
|                TJPConcreteSession                     |
|        (具体会话: 单连接管理 + 协议处理 + 状态机)           |
|  • 协议版本协商、智能重传                                 |
|  • 心跳检测 (TJPDynamicHeartbeat)                      |
|  • 消息确认机制 (可靠性保证)                             |
|  • 数据解析 (TJPMessageParser)                        |
+-------------------------------------------------------+
                          |
                          v
+-------------------------------------------------------+
|                 GCDAsyncSocket                        |
|              (底层套接字: 异步IO + 数据传输)               |
|  • 异步数据收发                                         |
|  • 连接建立/断开                                        |
|  • 底层网络通信                                         |
+-------------------------------------------------------+
```
- **门面模式**: 统一API入口，简化调用
- **分层设计**: 连接管理与消息处理分离
- **状态机**: 完整实现TCP连接生命周期管理
- **内存安全**: 严格的资源生命周期管理，自动回收避免泄漏
- **并发控制**: 读写分离与串行队列设计，确保线程安全与数据一致性
- **自适应策略**: 基于当前网络质量动态调整传输参数和重试策略
- **开闭原则**: 基于协议设计的可插拔架构，支持业务定制与扩展

### TLV数据协议设计
二进制高效通信协议，支持协议平滑升级和嵌套结构：

<table>
  <tr>
    <th width="25%">Tag (2字节)</th>
    <th width="25%">Length (4字节)</th>
    <th width="50%">Value (N字节)</th>
  </tr>
  <tr>
    <td>业务标识<br><code>0x1001</code>=文本消息<br><code>0x1002</code>=图片消息</td>
    <td>Value部分长度<br>(不含T和L字段)</td>
    <td>原始数据或嵌套TLV<br>(保留Tag <code>0xFFFF</code>标记)</td>
  </tr>
</table>
**示例数据包**：
文本消息 "Hello" 的TLV编码：
[10 01] [00 00 00 05] [48 65 6C 6C 6F]
Tag     Length        Value("Hello")

- 采用**大端字节序**，兼容不同硬件平台
- 支持**协议版本协商**，实现向前兼容
- 内置**校验机制**，确保数据完整性
## 生产级VIPER架构

在iOS项目中，采用VIPER架构模式进行分层设计，提高系统的可维护性和扩展性：
- **分层架构**：将网络层、业务逻辑层和UI层解耦，提升代码可维护性。
- **Typhoon注入式框架**：使用Typhoon框架进行依赖注入，减少类之间的耦合，便于单元测试和功能扩展。
```
+-----------------+      +------------------+      +-----------------+
|                 |      |                  |      |                 |
|    View         | <--> |    Presenter     | <--> |   Interactor    |
| (UI Components) |      | (Coordinator)    |      | (Business Logic)|
|                 |      |                  |      |                 |
+-----------------+      +------------------+      +-----------------+
                             ^                        |
                             |                        |
                      +----------------+         +---------------------+
                      |   Entity       |         |     Router          |
                      |  (Data Models) |         | (Navigation Logic)  |
                      +----------------+         +---------------------+
```
### VIPER架构在IM场景中的应用

基于VIPER架构的消息处理系统特别适合IM场景，提供:
- **消息状态管理**: 完整支持发送中、已发送、已读等状态流转
- **多渠道路由**: 支持文本、图片等不同消息类型的专用处理流程
- **UI渲染优化**: 分离数据处理与界面渲染，提升复杂聊天界面性能
- **测试友好**: 业务逻辑完全独立，单元测试覆盖率可达90%以上

## 项目结构
```
iOS-Network-Stack-Dive
# 项目结构构思（后续会根据实际情况调整）

iOS-Network-Stack-Dive/
├── Docs/                           # 文档
│   ├── ArchitectureExtensions/                
│   │   └── AspectLoggerDesign.md 
│   ├── CoreNetworkStackDoc/   
│   │   ├── 轻量级多路复用架构设计.md
│   │   ├── 协议流程解析图.jpg  
│   │   ├── TCP链路流转图.jpg       
│   │   ├── 单元测试用例文档
│   │   ├── ProtocolParseDesign.md       
│   │   ├── TJPNetworkManagerV2Design.md     
│   │   └── TJPNetworkV3FinalDesign.md   
│   ├── VIPER-Integration/   
│   │   ├── VIPER-Design.md    
│   │   └── VIPER-RouterGuide.md
│   └── RFC/                       # 协议标准文档
│       ├── RFC793-TCP.pdf         
│       └── RFC768-UDP.pdf
├── Labs/                          
│   ├── NetworkFundamentals/       
│   │   ├── Lab1-Socket-API/       # Socket实践
│   │   └── Lab2-NSStream-Analysis/ # 流解析实验
├── ArchitectureExtensions/       
│   ├── VIPER-Integration/         # 生产级VIPER架构
│   │   ├── NetworkService/        # 网络服务层
│   │   │   ├── ConnectionManager/ # 连接池管理
│   │   │   └── ProtocolAdapter/   # 协议适配器
│   │   ├── VIPER-Demo/       		 # VIPER架构演示
│   │   └── DI Container/          # 依赖注入实现
│   └── AOP/                       
│   │   └── LoggingAspect/         # 日志追踪切面
│   └── NetworkMonitor/            # 网络监控
├── CoreNetworkStack/    
│   ├── V1_BasicFunction/          # 最初演示版本（演示TCP问题，并解决问题）
│   ├── V2_Concurrency/            # 多并发版本（单链接，此项目中更多用于演示作用）
│   ├── TJPIMCore/            		 # IM核心，多路复用通讯框架
│   └── TransportLayer/            # 传输层Mock
└── ProductionBridge/              
    └── VIPER-Sample/              # 真实项目代码片段
        └── MessageModule/         # 消息模块实现
```

## 版本历史
<details>
<summary><b>📋 版本历史</b></summary>

- **v1.0.0**：网络框架基础核心功能基本完成、生产级VIPER架构演示完成
- **v1.0.1**：修复了因libffi编译导致无法在模拟器运行的问题
- **v1.1.0**：新增全链路追踪、关键指标采集（网络质量/成功率/延迟）并添加演示Demo，引入序列号分区机制，整体逻辑优化
- **v1.2.0**：协议改造为TLV结构，支持协议无缝升级，整体逻辑重构，消息构造和解析逻辑发生本质变化，详见Doc
- **v1.2.1**：完善了消息错误机制，遵循单一职责拆分了数据包解析、组装，抽象了连接管理类，优化了握手交换协议版本信息逻辑
- **v1.3.0**：升级动态心跳机制，结合App状态+网络状态，使用更成熟稳定的方案动态调整心跳频率；埋点功能优化，提供更全面的埋点维度
- **v1.3.1**：新增缓冲区配置策略，改造环形缓冲区和传统缓冲区并行，新增轻量级智能切换机制保证运行时无缝切换，增强缓冲区监控调试
- **v1.4.0**：新增会话连接池，整体架构加入池化层，在保持API兼容的前提下，大幅提高性能。支持会话复用、按类型分池存储、负载均衡策略，状态监控升级
- **v1.5.0**：新增消息已读机制，增加聊天实战Demo，当前支持文字消息发送并整体演示消息状态流转。后续聊天页面迭代至VIPER架构


</details>

## 后续迭代计划
- **运营商网络适配**: NAT超时处理、运营商防拦截
- **极端环境支持**: 智能升降级策略、极端弱网优化、多级故障恢复
- **高性能传输**: 大文件传输、QoS流量控制
- **IM组件库**: 防腐层设计、聊天UI组件、VIPER架构示例

## 贡献
欢迎**任何开发者贡献代码、改进文档、提出意见和建议！** 如果你有关于iOS网络栈的实践经验或心得，欢迎提交PR来丰富本项目。


## License
本项目遵循 **MIT 许可证**，详细信息请查看 [LICENSE](./LICENSE) 文件。

如果这个项目对你有帮助，请点个 ⭐ Star 支持！

<details>
<summary><b>推荐学习资源</b></summary>

### 书籍与文档
- 《计算机网络：自顶向下方法》- 经典教程
- 《TCP/IP详解》- 协议深度解析
- [Apple iOS Network Programming Guide](https://developer.apple.com/documentation/foundation/networking)

### 工具与开源项目
- [CocoaAsyncSocket](https://github.com/robbiehanson/CocoaAsyncSocket) - iOS Socket编程库
- [Wireshark](https://www.wireshark.org/) - 网络协议分析工具
- [Typhoon](https://github.com/appsquickly/Typhoon) - 依赖注入框架
</details>

## 许可与免责声明
本项目采用MIT许可证，供个人学习和研究使用。使用时请注意：

1. 允许修改和分发，但建议不要直接用于商业产品
2. 使用本项目时请确保符合数据隐私法规
3. 由于网络环境复杂多变，使用前请充分测试
4. 作者不对因使用本项目可能导致的任何问题负责

详情请查看[LICENSE](./LICENSE)文件。

## 特别致谢
感谢提出质疑的开发者！您的监督促使我更好地践行开源精神。任何疑问或建议，欢迎通过 issue 或 discussion 提出。

—— 项目维护者  
*更新于 2025.06.07*

