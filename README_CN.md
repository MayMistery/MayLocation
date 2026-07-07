<p align="center">
  <img src="Resources/AppIcon.png" width="128" height="128" alt="MayLocation Icon">
</p>

<h1 align="center">MayLocation</h1>

<p align="center">
  <strong>macOS 位置模拟器 & 设备指纹随机化工具</strong><br>
  <sub>向目标进程注入伪造 GPS 坐标和虚构设备身份。无需关闭 SIP，无需 root，无需硬件。</sub>
</p>

<p align="center">
  <a href="README.md">English</a> •
  <a href="#功能">功能</a> •
  <a href="#安装">安装</a> •
  <a href="#使用方法">使用方法</a> •
  <a href="LICENSE">MIT 许可证</a>
</p>

---

## 功能

**位置模拟**
- 地图点击直接设置坐标
- 真实 GPS 漂移模拟（高斯随机游走，有界半径）
- 冷启动模拟（精度从差到好，~15s 渐进，模拟真实 GPS 收星过程）
- NMEA-0183 TCP 服务器（端口 4352），供外部工具消费
- 通过 Unix Socket IPC 实时更新坐标

**指纹随机化**
- 硬件 UUID 和序列号（IOKit hook）
- MAC 地址和主机名（Network hook）
- CPU 型号/核心数、内存大小（Sysctl hook）
- 应用自存 ID 文件，如 Claude 的 `ant-did`（Filesystem hook）
- WebGL 渲染器字符串（OpenGL hook）
- Profile 系统：生成、保存、切换完整的虚假设备身份

**注入引擎**
- 通过 `DYLD_INSERT_LIBRARIES` 启动应用（零配置）
- 通过 `task_for_pid` 附加到运行中的进程
- 支持 Debug 构建和侧载应用（.dmg、Homebrew、Electron）

## 系统要求

- macOS 26 (Tahoe) 或更高
- Swift 6.0+ 工具链
- 运行时注入需要一次性执行：`sudo DevToolsSecurity -enable`

## 安装

```bash
git clone https://github.com/user/MayLocation.git
cd MayLocation
make run
```

构建命令：
```bash
make          # Debug 构建 → MayLocation.app
make release  # Release 构建
make run      # 构建并启动
make clean    # 清理
```

## 使用方法

### 1. 设置位置

- **点击地图** — 将 pin 放置到任意坐标
- **搜索** — 支持地址、POI 名称，或直接输入坐标（如 `1.28, 103.86`）
- **手动输入** — 在 Coordinates 区域精确填写

### 2. 注入目标

点击 "Launch App..." → 选择任意非加固应用 → 应用会带着 hook dylib 启动，目标进程立即看到伪造坐标。

### 3. 指纹 Profile

切换到 Fingerprint 标签页 → "Randomize All" 一键生成完整的虚假设备身份。所有修改自动同步到已注入的目标。

### 4. NMEA 输出

模拟运行时，任何 NMEA 客户端可连接：
```bash
nc localhost 4352
```

## 架构

```
MayLocation.app
├── SwiftUI (分屏面板：控制 + 地图)
├── GPS 模拟引擎 (漂移、冷启动、卫星模型)
├── 协调服务器 (Unix Socket IPC)
├── NMEA TCP 服务器 (端口 4352)
└── 注入引擎 (DYLD / task_for_pid)

libMayHook.dylib (注入到目标进程)
├── CLLocationManager swizzle (位置)
├── IOKit hook (UUID、序列号)
├── Network hook (MAC、主机名)
├── Sysctl hook (CPU、内存、型号)
├── Filesystem hook (应用 ID 文件)
└── Renderer hook (WebGL 字符串)
```

## 支持的目标

| 类型 | 支持 | 方式 |
|------|------|------|
| 自己的 App（Debug 构建） | ✅ | DYLD_INSERT_LIBRARIES |
| 侧载应用（.dmg、brew、Electron） | ✅ | DYLD 或 task_for_pid |
| App Store 应用（加固运行时） | ❌ | — |
| Apple 系统应用 | ❌ | — |

## 工作原理

不尝试修改 macOS 系统级位置服务（需要关闭 SIP），MayLocation 采用**消费侧拦截**方案：

1. 将 `libMayHook.dylib` 注入目标进程
2. 使用 ObjC Runtime 在运行时 swizzle `CLLocationManager` 方法
3. 使用 [fishhook](https://github.com/nicedayzhu/fishhook) 风格的运行时符号重绑定 hook C 层 API
4. 目标进程看到的是伪造数据 — 无需修改系统

## 许可证

[MIT](LICENSE)
