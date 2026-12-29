---
title: "不用月付百美元买 Pro！4 天暴涨 2.9 万星的 Freefall 实测：开源跨平台平替 OpenAI Skydive，动嘴让 AI 看屏操控电脑"
published: 2026-12-19
description: "OpenAI 发布 macOS 独占且绑定高价 Pro 订阅的语音控屏功能 Skydive 后，MIT 开源替代品 Freefall 上线 4 天飙升至 29,469+ Star、v0.3.0 安装包下载破 7.3 万。本文在 Windows 11 真机上实测了 Freefall 的体检、演练、193 条安全单测与 50 轮速度基准，并从源码拆解其 Rust/Swift 跨平台无抢鼠后台架构、2356 行安全闸门与 9 工具 MCP 服务。"
image: /images/freefall-ai-agent/cover.webp
tags:
  - Freefall
  - AI Agent
  - Computer Use
  - MCP
  - Rust
  - 开源实战
  - 效率工具
category: 热点拆解
---

2026 年 12 月 14 日，OpenAI 在 ChatGPT 桌面端上线了实时语音加看屏操控功能 **Skydive**——对着电脑说话，大模型直接看懂屏幕流并帮你点击、输入、操作软件，不再像早期计算机操控代理那样“截一张图、等几秒、点一下”。

但普通用户想用上它，面前立刻摆着三道门槛：

- **高价订阅与地区限制**：首发仅面向 **ChatGPT Pro（$100–$200/月）** 与 Business Premium，且将欧洲经济区、英国与瑞士排除在外；
- **系统与模型双锁定**：仅支持 **macOS**，且底层完全绑定 OpenAI 自家云端模型，既用不了 Windows / Linux，也不能切换 Claude、Gemini、DeepSeek 或本地 Ollama；
- **数据流向黑盒**：实时屏幕视频流与麦克风音频流必须直传闭源云端，难以做单应用隔离或纯本地语音转写。

就在 Skydive 发布仅仅 **24 小时后（12 月 15 日）**，开发者 Walid Boulanouar 在 GitHub 放出了 MIT 协议开源替代项目 **[Freefall](https://github.com/walidboulanouar/freefall)**。上线短短 **4 天**，仓库迅速飙升至 **29,469+ Star、5,122 Fork**；12 月 17 日发布的 `v0.3.0` 跨平台安装包在 48 小时内累计下载突破 **73,340 次**（其中 macOS DMG 39,788 次、Windows x64 MSI 29,720 次、Linux AppImage 3,832 次）。

它到底是趁热点凑出来的壳子，还是真能落地干活的系统级工程？我直接在这台 **Windows 11（Python 3.13.15、2560×1600 屏幕）** 笔记本上克隆了 `v0.3.0` 源码，跑了一轮完整的本机实测与核心代码拆解。

---

## 一、Windows 11 本机实测：193 条安全测试全过，50/50 速度基准跑满

不依赖任何付费 API Key，Freefall 原生自带离线 `fake:demo` 脚本模型与本地 `local` 决策器，安装 Python CLI 后直接就能在本机做零风险体检、抓屏演练与速度压测。

### 1. 环境体检与离线演练（`freefall doctor` & `dry-run`）

执行 `freefall doctor` 后，它会一次性检查终端屏幕捕获能力、输入注入权限、显示器分辨率与当前光标坐标，并扫描 9 家云端模型环境变量（**仅打印变量名，绝不回显密钥值**）以及本机 3 个本地兼容服务（`Ollama`、`LM Studio`、`vLLM`）。

接着运行离线演练命令：

```bash
freefall run --dry-run --provider fake:demo --decider local --text "search for Jev"
```

本机实测关键输出如下（未向系统注入任何真实点击或按键）：

- **变化帧捕获**：自动识别 `2560×1600` 主屏并等比缩放到 `1280×800`（单帧 JPEG 仅 **74 KB**，编码耗时 **23.3–25.4 ms**），且只发送发生变化的新帧；
- **全局急停钩子先就绪**：在规划开始前即启动输入监听（`input tap on: Esc twice within 1 s stops everything`）；
- **安全闸门默认闭环拦截**：流式输出 5 条指令、总调度延迟约 **260–271 ms**（调度本身仅 `2 ms`），即使在 `risk=0.00` 的情况下，第 4 条 `type "hello from Freefall"` 仍触发了 **`gate: confirm [the focused element is unknown]`**——只要无法确认当前聚焦的是普通输入框，安全闸门宁可拦下来等你确认，也绝不盲目敲字。

### 2. 安全闸门单测 + 本机速度基准实测

随后我在同一台 Windows 11 笔记本上运行了安全闸门与本地快捷指令测试套件（`tests/test_instant.py`、`test_gate_typed_line.py`、`test_gate_self_launch.py`），结果 **193/193 全部通过（耗时 11.34 秒）**。

再运行官方自带的离线端到端速度基准脚本 `scripts/bench_speed.py`（模拟语音结束到首帧反馈、指针落点与动作确认的纯框架开销，5 大场景各跑 10 轮）：

| 实测场景（Windows 11 · Python 3.13） | 视觉反馈 p50 | 指针落点 p50 | 首动作确认 p50 | 规划模型调用 | 帧上传数 | 通过率 |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **`scroll`（本地快捷翻页）** | **26 ms** | **26 ms** | **56 ms** | **0.0 次** | **0.0 帧** | **10 / 10** |
| **`click`（像素点击 + 安全检查）** | -4 ms | **30 ms** | **60 ms** | 1.0 次 | 3.0 帧 | **10 / 10** |
| **`search`（定位输入 + 按钮）** | 0 ms | **70 ms** | **104 ms** | 1.0 次 | 3.0 帧 | **10 / 10** |
| **`answer`（读屏文字回答）** | 10 ms | — | 104 ms（首字） | 1.0 次 | 2.0 帧 | **10 / 10** |
| **`find`（应用内查找）** | 34 ms | — | **102 ms** | 1.0 次 | 3.7 帧 | **10 / 10** |

> 补充参考：在官方 Apple M1 Pro（macOS 原生 Swift 客户端）的 20 轮零模型延迟测试中，`scroll` 本地快捷指令中位响应低至 **23 ms（p95 27 ms）**；叠加实测云端大模型首字时间（如 OpenRouter 上的 Gemini 3.1 Flash Lite 约 1.2s）后，本地快捷指令仍稳定在 **24 ms** 左右，完全不走云端。

---

## 二、拆解源码：为什么它敢说自己是「零抢鼠」系统级架构？

翻开仓库里的 770 个文件（包含 **226 个 Python 测试文件**、macOS Swift 原生工程与 Rust 跨平台工作区），就能一眼看出 Freefall 的四段式核心设计：

![Freefall 零抢鼠语音控屏四段式架构](/images/freefall-ai-agent/architecture.webp)

### 1. macOS 原生 Swift + Windows / Linux 纯 Rust 客户端

Freefall 将“大脑（Brain）”与“手脚（Client）”彻底解耦，双方通过本机回环 WebSocket（`ws://127.0.0.1:8765/v1/session`）通信：

- **macOS 客户端（`app/`，Swift）**：基于 `ScreenCaptureKit` 做变化门控捕获，通过原生 Accessibility 树读取元素编号 `#N`，配合悬浮小助手显示 7 种实时状态；
- **Windows 客户端（`clients/windows/`，纯 Rust）**：直接调用原生 `Windows.Graphics.Capture` + D3D11 + `IUIAutomation`（`uia.rs`、`background.rs`、`hooks.rs`）。值得一提的是，作者连很多实战坑都做了显式隔离——例如禁止 `--private WindowsTerminal`（防止多标签页串窗误操作）和 `ApplicationFrameHost`（必须绑定实际商店应用进程如 `Notepad`、`CalculatorApp` 的精确 PID 与创建时间）；
- **Linux 客户端（`clients/linux/`，纯 Rust）**：同时支持 X11 与 Wayland Portal，共享同一套 Rust 核心协议层（`clients/core`）。

### 2. 四种操控模式：默认「后台模式」彻底告别抢鼠标

传统 AI 控电脑最烦人的一点，是它一动鼠标你就只能干瞪眼看着。Freefall 把操控权限拆成了 4 档，且桌面端默认使用 **Background 后台模式**：

| 模式 | 底层行为 | 你的鼠标指针 | 当你动鼠标或敲键盘时 |
| :--- | :--- | :---: | :--- |
| **Dry-run（演练）** | 完整规划并在屏幕上展示落点，**不发送任何真输入** | 完全不动 | 立即中止当前演练 |
| **Background（默认后台）** | 通过系统无障碍接口（AX / UIA `InvokePattern`、`ValuePattern`）直接操作目标应用 | **纹丝不动** | 互不干扰，你照常在别的应用里办公 |
| **Drive（真键鼠接管）** | 像真人一样调用系统真实键鼠输入（需在设置中显式开启） | 移动 | **你的输入永远优先**：立刻暂停并释放全部按住的按键 |
| **Guide（画圈引导）** | 回答“这个功能在哪”，在屏幕覆盖层画圈、高亮、拉箭头；**底层硬拒绝所有点击/输入指令** | 完全不动 | 供你跟着视觉标注一步步操作 |

### 3. 2,356 行零信任安全闸门（`src/freefall/safety/gate.py`）

把电脑控制权交给 AI，安全设计才是决定能不能日常使用的分水岭。打开 `src/freefall/safety/gate.py`，里面写了足足 **2,356 行** 防御逻辑，按 4 层顺序逐行校验每一条流式输出的指令：

1. **硬拒绝危险终端命令**：拦截向 Shell 管道执行的网络脚本（`curl ... | sh`、`wget ... | bash`、`powershell -`、`sudo` 等），甚至专门使用 Python 3.11+ 占有量词正则（`\s*+`）消除了 2000 字符级输入的 ReDoS 灾难性回溯（实测最坏耗时 `< 12 ms`）；
2. **不可逆操作强制确认**：删除文件（`Shift+Delete` 等）、退出应用、关闭窗口/标签页、发送快捷键，乃至**包含换行符的输入文本**（防止中途触发回车误发聊天消息），全部强制弹窗确认；
3. **关键词硬下限覆盖模型打分**：即便快速决策模型给某次点击打了低风险分，只要目标按钮或弹窗包含 `Delete`、`Send`、`Submit`、`Pay` 等高危语义词，闸门仍强制拦截询问；
4. **密码框硬件级盲区 + 离线急停**：Windows UIA 与 macOS AX 均缓存 `IsPassword` 属性，密码框内容**永远不进入缓存也不被读取**；任意模式下 **1 秒内双击 Esc** 立即中止任务并释放所有已按下按键（Windows 通过独立线程的 `WH_KEYBOARD_LL` / `WH_MOUSE_LL` 低级钩子监听；若钩子线程意外失效，会话会直接当作双击 Esc 紧急停机）。

### 4. 内置 9 工具 MCP 服务器：直接给 Claude Code / Codex / Cursor 装上「眼睛和手」

除了语音直控，Freefall 还自带标准的 `freefall mcp`（支持 stdio 与带 Bearer Token 鉴权的 `127.0.0.1` 本地 HTTP），直接向其他 AI 编程助手暴露 9 个受同一套安全闸门保护的工具：

- `freefall_observe`：获取最新屏幕帧、当前模式与任务状态；
- `freefall_run_task` / `freefall_task_status` / `freefall_tasks`：发起并追踪桌面任务；
- `freefall_act` / `freefall_decide` / `freefall_point`：流式执行指令、请求安全/完成决策、或交由可选指针模型（如 `Dexter-1 0.8B`）精准定位按钮；
- `freefall_stop` / `freefall_set_mode`：急停或切换 4 种模式。

---

## 三、同台对比：Freefall v0.3.0 vs OpenAI Skydive

| 对比维度 | **Freefall v0.3.0** | **OpenAI Skydive** |
| :--- | :--- | :--- |
| **开源与协议** | **完全开源（MIT）** | 闭源 |
| **费用门槛** | **软件免费**，自带 API Key 按量付费，或零成本接本地模型 / 已有 ChatGPT 订阅（经 Codex CLI） | 需订阅 **ChatGPT Pro（$100–$200/月）** 或 Business Premium |
| **支持平台** | **macOS 14+（Apple Silicon）、Windows x64（预览）、Linux x86_64（预览）** | 仅 macOS（首发未开放 EEA / 英国 / 瑞士） |
| **大模型选择** | **任意模型**：OpenAI / Anthropic / Gemini / DeepSeek / OpenRouter / Ollama / LM Studio / vLLM | 仅 OpenAI 自家模型（GPT-6.1 Terra） |
| **本地语音与隐私** | 支持 `whisper:small` / `parakeet:v3` / `whisper-local`（锁定 `127.0.0.1`），支持单应用私密捕获，**零遥测** | 音视频流直传 OpenAI 云端 |
| **常用指令延迟** | 翻页/缩放/切标签等走本地快捷通道 **~23 ms p50（0 模型调用）** | 全程依赖云端实时流 |
| **多 Agent 扩展** | 原生 **9 工具 MCP**（Claude Code / Codex / Cursor） | 无公开 MCP 接口 |

> 客观提醒两点当前版本的实际边界：第一，Windows 与 Linux 客户端在 `v0.3.0` 仍标注为预览版，Windows `.msi` 尚未做商业代码签名，且无头命令行版 `freefall-windows` 暂未开放 `--mode drive`（默认支持 `dry-run`、`background` 与 `guide`）；第二，macOS 预编译包目前仅支持 Apple Silicon（M 系列芯片），不支持 Intel Mac。另外如果你更偏好纯 Rust 极简轻量方案，同期开源生态里还有 ~17 MB 的 `lymvista/DeskDive` 值得顺带关注。

---

## 四、3 步零门槛上手指南

### 第一步：安装客户端或 Python CLI

- **macOS 一键脚本**（自动校验 `SHA256SUMS`，免 `sudo`）：
  ```bash
  curl -fsSL https://walidboulanouar.github.io/freefall/install.sh | sh
  ```
- **Windows / Linux 安装包**：直接前往 [GitHub Releases v0.3.0](https://github.com/walidboulanouar/freefall/releases/latest) 下载 `Freefall-windows-x64.msi`（约 31 MB）或 `Freefall-linux-x86_64.AppImage`。
- **源码 Python CLI（全平台适用）**：
  ```bash
  git clone https://github.com/walidboulanouar/freefall && cd freefall
  python -m venv .venv && pip install -e ".[dev]"
  freefall doctor
  ```

### 第二步：零密钥先跑一遍离线演练，再按需切模型

不需要急着填 API Key，先跑一遍离线 Dry-run 确认权限与画面捕获正常：

```bash
freefall run --dry-run --provider fake:demo --decider local --text "scroll down"
```

确认无误后，用 `vendor:model` 字符串自由切换任意云端或本地模型（例：OpenRouter、DeepSeek、本地 Ollama）：

```bash
# 接 OpenRouter 上的 Claude Haiku 5.5
freefall serve --provider openrouter:anthropic/claude-haiku-5.5 --decider local

# 或完全纯本地运行（Ollama + 本机离线语音 Parakeet / Whisper）
freefall speech-model install whisper:small
freefall serve --provider ollama:qwen3-vl --stt whisper:small --decider local
```

### 第三步：一行接入你的 AI 编程助手（MCP）

- **Claude Code**：
  ```bash
  claude mcp add freefall -- freefall mcp
  ```
- **Cursor / Antigravity（`mcp.json`）**：
  ```json
  {
    "mcpServers": {
      "freefall": {
        "command": "freefall",
        "args": ["mcp"]
      }
    }
  }
  ```

---

## 总结

OpenAI Skydive 证明了“语音 + 连续画面流”是下一代桌面交互的正确方向，而 **Freefall** 在 4 天内用扎实的跨平台工程给出了开源社区的回应：**把模型选择权、本地隐私边界和零抢鼠后台执行权重新交回用户手里**。

无论你是想在 Windows / Mac 上体验动嘴操控电脑，还是想给手头的 Claude Code / Cursor 装上一套带安全闸门的跨平台桌面操作能力，现在都可以先用它的离线演练模式零成本试一试：

- **官方开源仓库（MIT）**：[github.com/walidboulanouar/freefall](https://github.com/walidboulanouar/freefall)
- **三端安装包下载（v0.3.0）**：[github.com/walidboulanouar/freefall/releases/latest](https://github.com/walidboulanouar/freefall/releases/latest)
