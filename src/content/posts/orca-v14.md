---
title: "Orca v1.4.322 实战拆解：21.3 万星 MIT 多智能体开发工作台（Worktree 并行、SSH 远端与手机审批）"
published: 2026-12-27
description: "梳理 stablyai/orca v1.4.322（2026-12-24）的核心能力：Bots 入口、主从编排、隔离 Worktree、Chat/CLI 互切、SSH/云主机远端托管、iOS/Android 手机伴侣端与实际使用边界。"
category: "热点拆解"
tags: ["Orca", "AIAgent", "ClaudeCode", "Codex", "开源项目"]
image: "/images/orca-v14/cover_16x9.webp"
---

当开发者开始同时使用 Claude Code、Codex、Grok 或 Cursor CLI 处理多个任务时，开满屏幕的终端窗口很快就会失控：上下文割裂、文件互相覆盖、笔记本合盖任务中断。截至 2026 年 12 月 25 日，GitHub 上的 **stablyai/orca**（`v1.4.322`，发布于 2026-12-24）已累计 **213,008 Stars**、**13,848 Forks**（`MIT` 协议），定位很明确：**Bots inside of your ADE**——让你用自己原有的订阅，在桌面、远端主机和手机上统一编排一整队 Agent。

| 维度 | 核验信息（依据官方仓库 README 与 v1.4.322 Release） |
| :--- | :--- |
| **仓库与版本** | `stablyai/orca` · `v1.4.322`（2026-12-24） |
| **开源协议** | `MIT`（官网 `https://orca.dev`） |
| **支持代理** | Claude Code、Codex、Grok、Cursor、Copilot、Muse Code、DeepSeek Harness、OpenCode、Antigravity 等任意终端 Agent |
| **桌面平台** | macOS / Windows / Linux |
| **移动端伴侣** | iOS App Store、Google Play、官方独立 Android APK（`android-v0.0.83`） |

![Orca v1.4.322 多智能体 ADE 与远程协作架构](/images/orca-v14/arch_16x9.webp)

## 一、四个最核心的工作流改变

1. **Orca Bots 与定时触发**：可从 Slack、Linear 或 GitHub 触发 Bot 修复 bug、发起 PR，也可配置工作日定时任务或 PR/CI 事件触发；Bot 的人设与记忆是可审查的纯 Markdown 文件（`SOUL.md`、`MEMORY.md`）。
2. **主从编排与 Parallel Worktrees**：把大任务交给主代理，自动拆解后为每个子代理开辟隔离的 Git worktree 并行施工，再汇总结果；同时支持在 Chat UI 与原始 CLI 之间无损切换同一对话。
3. **跨机托管（Run Anywhere）**：支持本机、配对 Remote Orca Server、任意 SSH 主机或每工作区独立云 VM。笔记本休眠后任务仍可在远端继续运行。
4. **手机伴侣端与审查闭环**：当 Agent 卡住需要决策时，iOS/Android App 接收通知并可直接在聊天卡片中回复；回到桌面后，支持在 Diff 逐行留批注回传 Agent，或用内置浏览器 **Design Mode** 点击页面元素复制 HTML、样式与选择器发进对话。

## 二、`v1.4.322`（2026-12-24）重点更新

- **跨窗口拖拽**：把 Bot、工作区、项目或标签页直接拖入另一 Orca 窗口，或将文件拖出到其他应用。
- **快捷键恢复关闭对话**：Mac 按 `⌘⇧T`、Windows/Linux 按 `Ctrl+Shift+T`，保留原对话内容、置顶状态与标签颜色。
- **支持 Muse Code**：可直接选择 Muse Code 跑对话或 Bot，查看回复、工具调用与用量。
- **移动端热更新卡片**：手机端直接回答 Bot 提问并统计已答数量，随桌面更新热更新。
- **PR 审查与 Windows 自定义安装目录**：合并按钮旁新增 Approve / Review；安装器支持自选目录。

## 三、上手前必须看清的 3 条边界

1. **不附带模型额度**：Orca 是 MIT 开源编排工作台，仍需绑定你自己已有的 Claude Code、Codex 等上游订阅或账号。
2. **每日迭代极快**：官方 README 明确提示“we ship daily”，团队协作或稳定生产环境建议锁定具体 Release 版本，避免无预警行为变化。
3. **权限审查不可省略**：Automations、Orca CLI 与 Computer Use 能直接驱动浏览器和桌面应用，建议定期检查 `SOUL.md`、`MEMORY.md` 以及自动化触发规则。

## 四、结语

如果只是偶尔跑单个命令行会话，原生终端足够轻量；但一旦进入多任务并行、远端托管和移动端协同阶段，Orca `v1.4.322` 提供了一套目前非常完整的 MIT 开源底座。你现在平时会同时开几个 Coding Agent 干活？欢迎交流实际搭配。