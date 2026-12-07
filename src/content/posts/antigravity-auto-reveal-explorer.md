---
title: "开源发布！补齐 Codex 同款体验：给 Google Antigravity 装上“后台静默自动打开资源管理器”插件"
published: 2026-12-07
description: "反重力（Antigravity）生成完 Word/PDF/图片/代码却没法像 Codex 一样一键在资源管理器中定位文件夹？开源零依赖后台 Hooks 插件 Auto-Reveal Explorer v1.1：回合结束汇总多选高亮、精准捕获 Python 脚本交付物、Win32 Shell.Application COM 后台零闪烁复用 + 10ms 防抢焦点守卫，彻底打通 AI 输出到交付的最后一百米。"
image: /images/posts/antigravity-auto-reveal-explorer-cover.webp
tags:
  - Google Antigravity
  - OpenAI Codex
  - Windows自动化
  - 开源项目
  - 效率工具
  - Win32
category: 工程实战
---

同时深度用过 **OpenAI Codex 桌面端** 和 **Google Antigravity（反重力）** 的朋友，大概率都有过一个特别微妙的落差感：

在 Codex 里，AI 写完文件后可以直接顺手 **Open in Explorer（在文件资源管理器中打开）**，一秒就能看到生成出来的文档、表格或压缩包；而切到 **Antigravity** 干重活时，它经常一口气帮你写完一整套代码、跑 Python 生成好 `.docx` 报告、`.pdf`、`.xlsx` 或高清配图——可等任务结束，**你得自己盯着回复里一长串路径，手动打开资源管理器一层层点进去，或者复制路径粘贴回车才能把文件拿出来用**。

尤其是反重力在没有激活工作区时，常把新项目放在 `%USERPROFILE%\.gemini\antigravity\scratch\<项目名>\` 这样极深的隐藏目录里，每次生成完交付物找文件都像在寻宝。

为了把这最后一百米的体验彻底补齐，我做了一个**极简、零第三方依赖、完全免费开源**的 Windows 后台 Hooks 插件：**[antigravity-auto-reveal-explorer](https://github.com/Sereneoned/antigravity-auto-reveal-explorer)**（同步开放 [Gitee 国内镜像](https://gitee.com/Sereneoned/antigravity-auto-reveal-explorer)）。

这篇文章不流水账罗列功能，重点复盘这个项目的**开发背景**，以及我们在真实打磨过程中依次撞上并解决的 **4 个核心工程痛点**（尤其是从 v1.0 升级到 v1.1 的“后台静默防抢焦点”机制）。

---

## 一、 开发背景：为什么简单写个 `explorer /select` 远远不够？

最初的想法非常朴素：既然 Antigravity 原生支持插件生命周期 Hooks（`PreInvocation` / `PostToolUse` / `Stop`），那在 `write_file` 后调一句 `explorer.exe /select,"<path>"` 不就完事了？

真正落到日常高频使用里，很快就会发现**“粗暴弹窗”比“不弹”更折磨人**，一口气撞上四个真实痛点：

### 痛点 1：一轮改写 10 个文件，桌面瞬间炸出 10 个资源管理器窗口
Agent 做一个功能或整理一份报告，单回合调用 `write_file` / `edit_file` 七八次是家常便饭。如果每写一次就弹一个窗口，屏幕瞬间被资源管理器糊满。

### 痛点 2：Python 脚本生成的 Word / PDF / 图片，根本不走 `write_file`！
实际工作里，最想立刻拿走的文件（`.docx`、`.pdf`、`.xlsx`、`.pptx`、`.png`、`.zip`）往往不是 Agent 用 `write_file` 直接写的，而是 Agent 调 `run_command` 跑了一段 Python 脚本落盘的！如果只监听文件写入工具，最核心的交付物反而全漏掉了。

### 痛点 3：内部草稿、日志和临时文件满天飞，一不小心就弹出一堆垃圾目录
Antigravity 内部会在 `brain/<会话ID>/` 下频繁写 Artifact、`scratch/` 临时脚本和 `.system_generated/logs/`，代码跑起来还有 `__pycache__`、`.git`、`node_modules`、Office `~$` 锁文件和系统 `TEMP` 文件；但与此同时，用户真正的新项目又常常建在 `antigravity/scratch/<项目名>/` 下——路径规则一刀切，要么乱弹窗、要么把正经项目误杀了。

### 痛点 4：刚做完 v1.0 一实测，立刻冒出最致命的体验问题——弹窗抢焦点！
当你切去别的窗口回消息、看文档、写代码，让 Antigravity 在后台慢慢跑任务，跑完那一刻资源管理器**“啪”地弹到屏幕最前面直接盖住你的窗口、抢走键盘焦点**，打断思路的烦躁感瞬间拉满。

于是有了 v1.0 → v1.1 最关键的一次进化：**「在后台静默打开就好，不用弹到桌面上来」**。

---

## 二、 工程架构：四段式无感交付流水线

为了把上面 4 个痛点一次性治本，**Auto-Reveal Explorer v1.1.0** 采用纯 Python 标准库 + Win32 原生接口设计了一套四段式后台架构（零 `pip install`、分离进程派发、异常全兜底，**永不阻塞 Antigravity 主链路**）：

![Auto-Reveal Explorer 四段式无感交付架构图](/images/posts/antigravity-auto-reveal-explorer-arch.webp)

### 1. 生命周期双通道捕获（不错过脚本生成的任何交付物）
插件在 `hooks.json` 中注册三个钩子：
- **`PreInvocation`**：标记新回合开始时间戳 `turn_started_at`、重置本轮待揭示列表；
- **`PostToolUse`**：实时拦截 `write_file`、`edit_file`、`generate_image` 等写入类工具路径，同时记录本轮是否发生过 `run_command` / `invoke_subagent` / `call_mcp_tool` 等变更活动；
- **`Stop`（回合结束汇总）**：除了聚合本轮记录的全部文件，还会触发 **`transcript_scan.py`** 快速读取当前会话 `transcript.jsonl` 尾部属于本回合的回复文本，提取其中的 `file:///` 链接与 Windows 绝对路径，并做两道严格校验：
  1. 本轮必须确实发生过写入/命令类变更活动（纯问答、纯只读查询回合 0 误触发）；
  2. 目标文件必须真实存在且修改时间 **`mtime >= turn_started_at`**（彻底过滤掉本轮只是顺手引用过的旧文件）。

### 2. 精准路径净化与多目录智能收敛（`path_filter.py` + `grouping.py`）
- **精确区分两个 `scratch`**：自动放行用户工作区、桌面/文档以及 `~/.gemini/antigravity/scratch/<项目名>/`，默认屏蔽内部 `brain/<会话ID>/scratch/`、内部 Artifact、`.system_generated`、系统 `TEMP`、`.git`、`__pycache__`、`node_modules` 及 `~$` 锁文件；
- **交付物优先打分 + `smart_collapse` 智能收敛**：同一文件夹下的多个文件自动去重合并成一次多选高亮；如果一轮写到了超过 2 个子目录（比如项目下的 `src/`、`tests/`、`docs/`），自动计算最长公共父路径收敛到**共同项目根目录**并高亮对应子目录，同时内置安全名单绝不上收至 `C:\`、用户家目录或 `scratch\` 根这种过于宽泛的路径。

### 3. v1.1 核心绝活：Win32 后台静默打开 + 10ms 防抢焦点守卫（`explorer_win.py`）
这是整个项目最花心思的一层。普通的 `explorer.exe /select` 不仅每次必弹前台、还只能选中 1 个文件；而 Win32 原生 `SHOpenFolderAndSelectItems` 虽然支持多选复用，依然会把窗口激活到前台。

为了实现真正的**“后台静默停靠任务栏 + 零闪烁复用 + 多文件一次高亮”**，v1.1.0 默认启用 `window_mode: "background_minimized"` 并分两路处理：

1. **文件夹已在资源管理器中打开 → 零闪烁原位刷新多选**：  
   通过 Windows 内置 **`Shell.Application` COM** 遍历 `Windows()`，精准匹配目标文件夹路径后，直接调用 `Document.SelectItem(item, flags)`（首项 `SVSI_SELECT | SVSI_DESELECTOTHERS | SVSI_ENSUREVISIBLE`，其余项 `SVSI_SELECT`）在后台原位刷新多选高亮——**窗口不弹、不闪、层级纹丝不动**。
2. **文件夹尚未打开 → `SW_SHOWMINNOACTIVE` + 10ms 防抢焦点守卫线程**：  
   调用 `ShellExecuteW(..., "open", folder, ..., SW_SHOWMINNOACTIVE)` 以最小化且不激活的方式把文件夹停靠在任务栏；同时针对 Windows 11 多标签资源管理器偶尔“偷偷恢复窗口抢前台”的怪癖，启动一个 **10ms 轮询的 Win32 `_SilentExplorerGuard` 后台守卫线程**，监控新出现或被激活的 `CabinetWClass` 窗口，第一时间保持其最小化并把焦点稳稳留在你当前窗口，随后在后台通过 COM 静默把本轮所有新产出文件一次性高亮选中！

你该写代码继续写代码、该看文档继续看文档；等你想拿文件时，**点一下任务栏上已经为你开好的文件夹图标，所有刚生成的文件已经整整齐齐高亮在里面等你直接拖走**。

---

## 三、 三种触发模式 + 三种窗口模式 + 自然语言随时控制

不同场景偏好不同，插件内置了完整的模式矩阵，既可以用 CLI 一行切换，也可以直接对 Antigravity 说人话（内置 `auto-reveal-explorer` Skill）：

| 维度 | 可选模式 | 适用场景 |
| :--- | :--- | :--- |
| **触发时机（`mode`）** | `on_turn_end`（**默认**） | 回合结束汇总一次打开，最安静、最适合批量产出 |
| | `immediate` | 每次写文件立即打开（带同目录冷却防抖），适合盯实时单文件产出 |
| | `manual` | 暂停自动打开，但持续记录历史，需要时说一句「打开上次输出」即可 |
| **窗口形态（`window_mode`）** | `background_minimized`（**默认**） | 后台静默最小化到任务栏，绝不弹到桌面抢焦点 |
| | `background_behind` | 在当前窗口后方打开，不抢输入焦点 |
| | `foreground` | 经典前台弹出（原生 `SHOpenFolderAndSelectItems` 多选定位） |

你甚至不需要记命令，直接跟反重力说：
- *“在资源管理器中打开刚才输出的文件所在文件夹”*
- *“暂停自动打开资源管理器”* / *“恢复自动打开”*
- *“把资源管理器自动打开切回前台弹出模式”*
- *“允许 Artifact 也触发自动打开”*

---

## 四、 30 秒一键安装与验证（Windows）

项目 100% 开源（MIT 协议，纯 Python 标准库，0 第三方依赖，自带 15 项单元测试全部通过）：

- **GitHub**：https://github.com/Sereneoned/antigravity-auto-reveal-explorer
- **Gitee 国内镜像**：https://gitee.com/Sereneoned/antigravity-auto-reveal-explorer

在 PowerShell 中执行三行命令即可完成全局安装：

```powershell
git clone https://github.com/Sereneoned/antigravity-auto-reveal-explorer.git
cd antigravity-auto-reveal-explorer
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

`install.ps1` 会自动把插件同步到 `~/.gemini/config/plugins/auto-reveal-explorer`，自动绑定当前环境 `python.exe` 绝对路径并运行 `doctor` 健康自检，**从下一轮对话起立刻无感生效，无需重启系统**。

如需手动调整配置或随时复查状态：

```powershell
$cli = "$env:USERPROFILE\.gemini\config\plugins\auto-reveal-explorer\scripts\auto_reveal_cli.py"

python $cli status                             # 查看状态与配置
python $cli window-mode background_minimized   # 后台静默最小化（默认）
python $cli window-mode foreground             # 切为前台弹出
python $cli mode on_turn_end                   # 回合结束汇总（默认）
python $cli open-last                          # 一键打开最近一次输出的文件夹
python $cli history                            # 查看最近产出历史
```

想卸载也同样干脆，一行 `powershell -ExecutionPolicy Bypass -File .\uninstall.ps1`（追加 `-PurgeData` 顺手清配置）干干净净零残留。

---

## 五、 小结

很多时候，决定一个 AI 开发工具“顺不顺手”的并不是模型又多了几分跑分，而是这些每天重复几十次的微小摩擦——**输出完文件不用再去翻路径、多文件不炸桌面、后台静默不抢焦点、想看的时候已经在任务栏高亮选好**。

如果你也在 Windows 上把 Google Antigravity 当主力日常工具，欢迎试试 **Auto-Reveal Explorer**，有任何顺手的小需求或边界场景反馈，欢迎直接来仓库提 Issue 或 PR！
