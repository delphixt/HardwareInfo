# 硬件信息查看器 · HardwareInfo

[![Platform](https://img.shields.io/badge/Platform-Windows%2010%20%2F%2011-2563EB)](#运行环境)
[![Delphi](https://img.shields.io/badge/Delphi-7%20VCL-EA580C)](#技术栈)
[![Size](https://img.shields.io/badge/EXE-0.94%20MB-10B981)](#核心优势)
[![Dependencies](https://img.shields.io/badge/Runtime%20Deps-0-10B981)](#核心优势)

一个用 **Delphi 7 原生 VCL** 编写的轻量级 Windows 硬件档案与实时监控工具：单个约 **0.94 MB** 的绿色 EXE，**零运行库 / BPL 依赖**，**离线运行**，**不加载内核驱动**，把 10 大类 421 项硬件信息、实时性能趋势和报告导出装进一个不到 1 MB 的程序里。

![HardwareInfo 宣传海报](screenshots/poster.png)

## 核心优势

| 优势 | 说明 |
| --- | --- |
| 🪶 体积小巧 | 完整功能打包为单个约 **0.94 MB**（982,528 字节）的 `HardwareInfo.exe`，绿色免安装，拷贝即用 |
| 📦 零依赖 | 不依赖 `.bpl`、.NET、VC++ 运行库或任何第三方 DLL；仅使用 Windows 自带系统 DLL |
| 🧾 信息全面 | 10 大分类、421 项硬件档案：系统、主板与固件、处理器、内存、显卡与显示、存储设备、网络适配器、电池与电源、音频与外设、温度与传感器 |
| 🧩 多元采集 | WMI 精简列查询 + 原生 Win32 API + PDH 性能计数器，缺项给出明确原因说明 |
| 🛡️ 安全克制 | 不加载内核驱动，普通用户权限即可运行；不写注册表、不生成配置/日志、不联网、不上传任何数据 |
| 📈 实时监控 | CPU、内存、磁盘读写、网络吞吐每秒采样；GPU 负载与显存占用由后台线程 PDH 采样，界面不卡顿 |
| 📊 报告能力 | 一键复制 / 导出 UTF-8 完整报告（421 项 + 实时指标快照 + 不可用说明），支持设备别名 |
| 🖥️ 现代界面 | 浅色卡片式布局，支持窗口自由缩放与响应式重排，最小 1100×720 仍不重叠、不截断 |
| ⚡ 轻量低耗 | 后台线程采集 + 主动收缩工作集：常驻工作集约 **10 MB**，空闲 CPU 占用极低 |
| 🧬 原生实现 | Delphi 7 Object Pascal 原生编译，无虚拟机、无解释器、无 pak 资源，启动迅速 |

## 界面预览

| 概览 | 实时监控 |
| --- | --- |
| ![概览](screenshots/overview.png) | ![实时监控](screenshots/live.png) |
| **处理器详情** | **存储设备详情** |
| ![处理器详情](screenshots/cpu.png) | ![存储设备详情](screenshots/storage.png) |
| **最小窗口 1100×720** | **放大窗口 1500×920** |
| ![最小窗口](screenshots/overview-min-1100x720.png) | ![放大窗口](screenshots/overview-large-1500x920.png) |

> 截图取自真实运行界面，1:1 抓取；存储设备截图中的磁盘序列号已做模糊处理。

## 功能一览

- **10 类硬件档案**：操作系统与固件、主板、CPU（型号/核心/缓存/指令集）、内存条（容量/频率/厂商/插槽）、显卡与显示器、物理磁盘 / 分区 / 逻辑卷（含 SSD/HDD 介质识别）、网络适配器、电池与电源、音频与外设、温度与传感器。
- **实时监控**：CPU 使用率、内存使用率、CPU 频率、磁盘读写速率、网络上下行、GPU 负载与显存占用、电池状态；30 秒 CPU / 内存趋势图 + 迷你趋势线。
- **概览卡片**：CPU、内存、GPU、存储、网络、电池与温度六张指标卡，配进度条与关键摘要。
- **响应式布局**：窗口尺寸变化时重排卡片、趋势图、属性表与侧栏；最小外框 1100×720，最大可全屏。
- **控制面板**：自动刷新间隔（5/10/30/60 秒，默认 60 秒）、自动刷新开关、立即刷新、复制完整报告、导出报告文件、设备别名、当前时间、采集状态。
- **报告**：剪贴板纯文本报告或导出的 UTF-8（带 BOM）文件，包含全部条目及不可用项的原因。
- **不可用信息处理**：参考 LiteMonitor 的产品思路，不加载驱动时对无法获取的温度等指标显示“不可用”并说明原因，而不是留空或显示错误数值。

## 快速开始

### 直接运行

下载 / 拷贝 `HardwareInfo.exe` 双击即可，无需安装、无需管理员权限、无需网络。

- 支持系统：Windows 10 / Windows 11（在 Windows 10 19045 x64 上完成完整功能验证）；32 位与 64 位 Windows 均可运行。
- 首次启动约 2 秒内显示窗口，后台线程约 4–6 秒完成全量硬件采集；期间界面可正常操作。

### 从源码编译

需要 **Delphi 7**（`dcc32.exe` 15.0）以及下列组件库源码（均为编译期静态链接，运行期不需要 BPL）：

- W11 Components（`TW11Card`、`TW11TextBlock`、`TW11NavigationView`、`TW11PropertyGrid`、`TW11Chart`、`TW11Sparkline`、`TW11StatusBar` 等）
- CnPack（`TCnPanel`、`TCnButton`）
- StControls（`TInlineEdit`、`TStTimeEdit`）

修改 `build.bat` 顶部四个路径变量（`DCC`、`W11`、`CNG`/`CNC`、`ST`）为本机实际路径后执行：

```bat
build.bat
```

等价命令：

```bat
dcc32.exe -Q -B -O+ ^
  -U"<Delphi7>\Components\W11" ^
  -U"<cnvcl>\Source\Graphic" -U"<cnvcl>\Source\Common" ^
  -I"<cnvcl>\Source\Common;<cnvcl>\Source\Graphic" ^
  -U"<SplitTimeEditPackages>\Delphi7" ^
  HardwareInfo.dpr
```

> 源码 `.pas` / `.dpr` / `.dfm` 均为 ANSI/GBK + CRLF、无 BOM，Delphi 7 IDE 可直接打开；若在 IDE 中编辑，请把上面的 `-U` / `-I` 路径加入 *Tools → Environment Options → Library* 的 Library Path / Search Path。

编译结果：`HardwareInfo.exe`，约 0.94 MB，`0 Error / 0 Warning`。

## 项目结构

```
HardwareInfo/
├─ HardwareInfo.dpr        程序入口
├─ HardwareInfo.rc/.RES    版本信息资源
├─ uMain.pas / uMain.dfm   主窗体：界面、响应式布局 LayoutAll、实时刷新、报告导出
├─ uHwCollect.pas          采集层：WMI 精简查询、Win32 API、PDH 实时指标
├─ uHwTypes.pas            数据模型与分类/条目定义
├─ build.bat               一键编译脚本（dcc32）
├─ screenshots/            README 用运行截图与宣传海报（已脱敏）
├─ README.md
└─ docs/                   本地完整文档（技术文档、修改清单、组件映射、
                           参数对照手册、验证报告、关于与帮助），
                           含本机路径/主机名等信息，不随仓库公开
```

## 技术栈

- **语言 / 编译器**：Delphi 7（Object Pascal / VCL，`dcc32.exe` 15.0，`-O+` 优化）；不依赖任何高版本 Delphi 特性。
- **界面**：W11 Components + CnPack + StControls，全部静态链接；主窗体由 `LayoutAll` 统一计算布局，`OnResize` 与 `ShowPage` 驱动重排。
- **采集**：
  - 静态档案：WMI / CIM 精简列查询（只取需要的字段，降低单次查询成本）；
  - 实时指标：`GetSystemTimes`、`GlobalMemoryStatusEx`、`CallNtPowerInformation`、`GetIfTable`、PDH `PhysicalDisk` / `GPU Engine` / `GPU Adapter Memory`；
  - 线程模型：全量采集在后台线程执行，完成后消息通知主线程更新，不阻塞界面；
  - 内存控制：采集结束调用 `SetProcessWorkingSetSize` 收缩工作集。
- **实测数据**（本机：Xeon E5-2643 v4 / 32 GB / GTX 1050 Ti）：
  - 采集 421 项 / 10 类，耗时约 5.8–6.4 秒；
  - 常驻工作集约 10–11 MB，私有提交约 16 MB，峰值约 31 MB；
  - 报告约 15,700 字符 / 521 行，导出 UTF-8 文件约 21.9 KB。

## 已知限制

- **CPU / GPU 温度**：不加载内核驱动时通常不可用，界面显示“不可用”；磁盘温度在 WMI 可靠性计数器可用时显示。这是“零驱动、零依赖”路线的有意取舍。
- **独立显卡显存**：WMI `AdapterRAM` 为 32 位字段，4 GB 以上显卡静态值显示 4095/4096 MB 上限（界面与报告均标注）；实时占用由 PDH 读取，不受此限制。
- **GPU 实时指标**：依赖 Windows 10 1709+ 的 PDH GPU 计数器，旧系统 / 部分虚拟机 / 驱动未注册计数器时显示“不可用”。
- **网络吞吐**：仅统计物理 / 已连接网卡，过滤虚拟适配器；无流量时为 0 B/s。
- **TPM 等信息**：部分条目需要管理员权限，普通用户运行时将标注“需要管理员权限”。
- **高 DPI**：程序为经典 DPI 模式，由系统缩放；可在 EXE 属性 → 兼容性 → 更改高 DPI 设置中调整。

## 隐私声明

- 纯本地读取，**不发起任何网络请求、不上传任何数据**。
- 不写注册表、不创建配置文件或日志文件；删除 EXE 即完全卸载。
- 仅在用户主动点击“复制完整报告”时写入系统剪贴板，或点击“导出报告文件”时写入用户选定的本地路径。
- 仓库中不包含任何主机名、用户名、序列号、本机路径、Token、日志或 IDE 配置文件；截图中的磁盘序列号已模糊处理。

## 致谢

- [LiteMonitor](https://github.com/Diorser/LiteMonitor)：在“不加载驱动时如何呈现无法获取的温度等信息”方面提供了产品思路参考。
- W11 Components、CnPack、StControls 开源组件库提供的现代 VCL 控件与工具。

---

本项目仅用于学习与个人使用；第三方组件库遵循其各自的开源许可，本仓库仅包含本项目的源码与文档。
