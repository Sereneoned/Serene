---
title: "GitHub 热点拆解 · 05｜Anarlog 2.0：会议里没来机器人，谁拿到了逐字稿？"
published: 2027-01-04
description: "Anarlog 2.0 不派机器人入会，录音留在电脑里，逐字稿却仍可能交给云端。沿着一句会议原话，拆开采集、转写、摘要与同步四个环节，说明如何断网核对原件，再算清桌面界面重写后省下的启动时间和空闲内存。"
category: "热点拆解"
tags: ["Anarlog", "会议纪要", "本地优先", "Rust", "GPUI"]
image: "/images/fastrepl-anarlog-whiteboard/cover_16x9.webp"
---

![GitHub 热点拆解 · 05｜Anarlog 2.0：会议里没来机器人，谁拿到了逐字稿？](/images/fastrepl-anarlog-whiteboard/arch_16x9.webp)

| 速览 | 结论 |
| --- | --- |
| 项目 | [fastrepl/anarlog](https://github.com/fastrepl/anarlog) · GitHub 热点拆解 · 05 |
| 热度快照 | 截至 2026-12-30，15,306 星，本周新增 2,923 星 |
| 桌面端 | Anarlog 2.0 用 Rust + GPUI 重写界面，沿用本地 SQLite 数据库 |
| 官方 macOS 基准 | 5,000 条笔记冷启动 4,404.8 → 248.7 ms；窗口可见时空闲内存 985.1 → 52.2 MiB |
| 数据去向 | 本机采集，转写与总结分别选模型；同步、分享另看设置 |
| 平台与许可 | macOS 15 起；Windows、Linux 仍为 Beta。仓库采用 MIT，`enterprise/` 另行授权 |

开会聊到预算，一个纪要机器人进了房间。主持人把它移出去，大家继续说。可如果另一位参会者正在用桌面软件听写，刚才那串数字最后会落在哪台机器上？

**参会名单只能告诉你谁进了房间，回答不了谁读过逐字稿。** 我看好 Anarlog 的理由，是它把录音、转写、归纳和保管拆成了几件可以分别做决定的事。这里最容易漏掉的一步，恰好发生在声音已经变成文字之后。

如果只想判断自己的电脑能不能用，先看第三节的机型表。关心会议内容能否留在本机，先看第一节的数据去向，再按文末的模拟会议做一次检查。

## 一、同一句预算，可能走两条路

假设会上说了一句「这笔预算暂时不批」。下面两种配置，参会列表完全一样，录音也都可以留在电脑里。

- **本机听写，本机归纳。** 设备采集声音，本地模型把它转成文字，再交给本机运行的语言模型整理。可以用 Ollama 或 LM Studio 提供本地模型服务。
- **本机听写，云端归纳。** 前半段没有变化。为了提炼决议，应用会把需要处理的文字发给选定的服务商。即使录音文件从未上传，对方也可能读到预算和审批意见。

这里有两个常见误会。**自己填 API 密钥，只说明用谁的凭据调用服务，不说明计算发生在哪里。** 同样，数据库放在本地，说明你保有一份记录，不代表别处一定没有副本。

| 环节 | 本机保留什么 | 什么情况下会发出去 |
| --- | --- | --- |
| 采集与转写 | 录音是本地文件；内置模型可在设备上转写 | 选择远程转写服务时，音频交给相应服务处理 |
| 笔记与摘要 | 笔记、逐字稿存入 SQLite；笔记可导出 Markdown | 选择远程语言模型时，需要处理的文字会交给服务商 |
| 问答与搜索 | 可向本机模型提问 | 已登录的聊天启用网页搜索时，搜索词会发往 Anarlog 托管服务 |
| 同步与分享 | 不用 Pro 时仅本地保存，可不注册账号录音和记笔记 | Pro 默认开启 CloudSync，完成加密设置后开始同步；分享另有规则 |

尤其要分清**加密**和**不传输**。前者解决数据如何受到保护，后者关心数据有没有离开设备。Anarlog Cloud 运行在美国。专业版用户若希望只在本地保留记录，应在 **Settings → Sync** 检查并关闭同步。

分享也不是简单的「发一份摘要」。按[分享文档](https://docs.anarlog.so/sharing)，单条分享会发送标题、会议时间、参会人和摘要，分享期间摘要还会更新。录音只有打开 **Share audio** 才会附上。分享文件夹则会发送文件夹说明和其中各条笔记的摘要，**没有摘要时发送笔记正文**，不含录音。把一份未经整理的草稿放进去之前，值得先想想谁能读到它。

## 二、2.0 的两笔账：等多久，占多少内存

Anarlog 1.4.35 用 Tauri 和系统 WebView 显示界面，也就是让系统提供的网页组件承载桌面窗口。2.0 换成了用 Rust 编写的 [GPUI](https://www.gpui.rs/) 原生界面。旧笔记仍在原来的 SQLite 数据库里。变化发生在你打开本子、浏览记录的这一层。

以下是**项目方公布的 macOS 对照数据**，并非本文独立复测。

| 测量条件 | 1.4.35 | 2.0 | 按原值计算 |
| --- | ---: | ---: | ---: |
| 5,000 条笔记列表，冷启动 | 4,404.8 ms | 248.7 ms | 4,404.8 ÷ 248.7 ≈ 17.7 |
| 窗口可见，空闲内存 | 985.1 MiB | 52.2 MiB | 985.1 − 52.2 = 932.9 MiB |

第一行换成日常体验，是从等四秒多到等约四分之一秒，每次冷启动少等约 4.16 秒。第二行对习惯整天开着笔记窗口的人更有意义：同一测试条件下，空闲内存降了约 94.7%。

这组数字没有测语音识别速度，也没有测本地大模型运行时的内存峰值。用 52.2 MiB 给整套离线会议流程做内存预算，会漏掉模型本身。Windows 和 Linux 的表现应另看[官方重写记录、测试样本与限制](https://anarlog.so/blog/rebuilding-anarlog-in-gpui/)。

## 三、能安装、能听写、能实时听写，是三个问题

「本地转写」只说明处理地点。如果你需要一边开会一边看逐字稿，批量处理就算全程离线，也未必符合需求。

| 设备 | 内置转写路径 | 选型提醒 |
| --- | --- | --- |
| 受支持的 Apple Silicon Mac | Soniqo 或 Apple Speech 实时转写；也可用 Whisper 分批处理 | 确认具体机型受支持 |
| Intel Mac | 使用本地转写服务器或自选服务商 | 能装桌面端，不等于能用内置实时转写 |
| Windows 10 / 11 x64、受支持的 Linux | 内置 Whisper 分批转写 | 在 x86-64 上，处理器须支持 AVX2、FMA、F16C、BMI2 |

第二个选择是负责摘要和问答的语言模型。可以连兼容 OpenAI 接口的本地服务，填入受支持服务商的自有密钥，或选用 Pro 的托管服务。**换摘要模型，不必同时换掉听写模型。**

这也给排查错误提供了顺序。先说「周五上线」，再改口「周五只发邀请，上线时间另定」。如果逐字稿把「只」漏了，先查听写；如果原话完整，摘要却写成「周五上线」，该检查的是归纳环节。换一个更贵的摘要模型，补不回录音里根本没采到的声音。

## 四、给编程助手查会议，先看它把答案交给谁

设想开发者准备改发布脚本，想确认上次会议为什么推迟上线。与其把整份纪要复制进聊天框，可以通过 Anarlog 的本地命令行启动检索服务：

```bash
anarlog mcp
```

MCP 在这里是一套让编程助手调用外部工具的约定。配置支持标准输入输出的客户端时，启动程序填 `anarlog`，参数填 `mcp`。客户端通过标准输入写入请求，从标准输出读取结果，这条通道不需要监听网络端口。

可以把检索问题写得更窄：「找出上次讨论上线日期时最后一次改口的原句，区分邀请日期和发布日期；没有明确结论就标明未定。」

**本地检索只管取回材料，不决定谁来读材料。** 如果编程助手把检索结果拼进远程模型的上下文，原话仍可能离开电脑。接入前应核对助手使用的模型和它会发送的内容。只需要确认发布日期时，也没必要把整场预算讨论交给它。

## 五、安装与校验：按系统选入口

### macOS 15 及以上

Apple Silicon 和 Intel 都能安装桌面端。使用 Homebrew 执行：

```bash
brew install --cask anarlog
```

也可以从[官方下载页](https://anarlog.so/download)取 DMG。Intel Mac 用户需另选转写方案。

### Windows 10 / 11 x64，Beta

在 PowerShell 中依次执行。第一条装 Microsoft Visual C++ 运行库，第二条从 Microsoft Store 安装 Anarlog。

```powershell
winget install --id Microsoft.VCRedist.2015+.x64 --exact --source winget
winget install --id XPDLN196NKSW10 --source msstore
```

### Linux，Beta

Debian 13、Ubuntu 24.04 及以上可用签名 APT 源或下载 `.deb`。旧系统有个容易误判的地方：项目方明确说，包可能装得上，程序却启动不了。以下是首次配置软件源的命令：

```bash
sudo apt update && sudo apt install -y curl ca-certificates
sudo install -d -m 0755 /etc/apt/keyrings
curl -fsSL https://anarlog.so/apt/anarlog-archive-keyring.asc \
  | sudo tee /etc/apt/keyrings/anarlog.asc > /dev/null
sudo chmod a+r /etc/apt/keyrings/anarlog.asc

sudo tee /etc/apt/sources.list.d/anarlog.sources > /dev/null <<'EOF'
Types: deb
URIs: https://anarlog.so/apt
Suites: stable
Components: main
Signed-By: /etc/apt/keyrings/anarlog.asc
EOF

sudo apt update && sudo apt install anarlog
```

之后随 `apt upgrade` 更新。Arch Linux 用户装好 `base-devel` 后，可用仓库提供的 PKGBUILD 构建：

```bash
mkdir -p anarlog-bin && cd anarlog-bin
curl -fsSLO https://raw.githubusercontent.com/fastrepl/anarlog/main/packaging/aur/anarlog-bin/PKGBUILD
makepkg -si
```

其他使用 glibc 2.39 及以上的 Linux 发行版可选 AppImage。上述 Linux 路径面向 x64 或 ARM64，具体选项见[桌面安装指南](https://docs.anarlog.so/desktop-installation)。

每次发布都在 [Releases](https://github.com/fastrepl/anarlog/releases/latest) 为各构建提供 SHA-256。手动下载安装包后，可以在 PowerShell 中执行下面两行，把输出与**同版本、同平台、同架构、同文件名**的校验值比较：

```powershell
$file = Read-Host '输入已下载安装包的完整路径'
Get-FileHash -LiteralPath $file -Algorithm SHA256
```

校验值一致，说明拿到的文件和发布方列出的文件一致。它回答不了另一个问题：安装后，你选择的服务会把数据送到哪里？

## 六、三个产品，三种取舍

以下对照采用 Anarlog 项目方在 2026 年 12 月整理的公开资料，具体可对读 [Granola 的转写说明](https://docs.granola.ai/help-center/taking-notes/transcription)和 [Otter 的参会助手说明](https://help.otter.ai/hc/en-us/articles/4425393298327-Otter-Notetaker-Overview)。

| 产品 | 是否需要机器人入会 | 记录与处理方式 | 更适合的需求 |
| --- | --- | --- | --- |
| Anarlog | 不需要 | 本地 SQLite，可自选本机或远程模型 | 想保有原件、独立替换模型 |
| Granola | 不需要 | 账户云端保存，本地有缓存；云端转写，不保留录音 | 团队希望直接使用托管的共享笔记空间 |
| Otter | 可选，桌面端可不用 | 工作区托管在云端，离线录音也要上传转写 | 本人缺席时，让可见的参会助手代为记录 |

企业选型还要核对两件事。第一，项目方没有宣称具备 SOC 2 报告、ISO 27001 认证或符合 HIPAA 要求。三者分别涉及审计报告、信息安全管理体系和美国医疗信息保护规定，不能用「开源」二字替代。第二，仓库主体采用 [MIT 许可](https://github.com/fastrepl/anarlog/blob/main/LICENSE)，涉及 `enterprise/` 目录时需另行核对授权。

## 七、正式开会前，做一次改口测试

先征得参会者同意，再决定是否记录真实会议。评估软件时，用自己的模拟对话就够了。

1. **准备。** 提前装好模型，把转写和摘要都指向本机。核对同步、分享和网页搜索设置，暂时不接远程编程助手。
2. **断网。** 录下「周五上线」和「更正一下，周五只发邀请，上线时间另定」。分别检查能否录音、转写、生成摘要。哪一步停下，就先查那一步依赖的服务。
3. **复核。** 关掉应用再打开，找到两句原话，回听录音，把笔记导出成 Markdown，用另一个编辑器打开。检查最终决定和改口过程能否分别找回。

这项检查能说明当前配置断网时可以完成哪些工作，不能证明恢复联网后永远没有数据传输。后一个问题还得回到同步、分享和模型设置。

我更愿意保留一份能复核的逐字稿，而不是只留一句流畅的结论。**摘要替人省下重听一场会的时间，原件则给人纠正摘要的机会。** 当两者发生冲突，你能不能不登录任何服务，自己找回那句改口的话？

> 配套 4K 手写白板解说视频已同步上线 B 站 / 抖音 / 小红书（搜索 `Sereneoned` 或 `Serene`）。
