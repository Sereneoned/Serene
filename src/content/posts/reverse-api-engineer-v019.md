---
title: "reverse-api-engineer v0.19.0 深度拆解：10 语言客户端、只读 MCP 与本地 --isolated 脱敏隔离"
published: 2026-12-30
description: "梳理 kalil0321/reverse-api-engineer v0.19.0（2026-12-23）的三种模式、10 语言客户端/CLI/MCP 生成、本地 --isolated Ollama 脱敏隔离机制及平台与合规边界。"
category: "热点拆解"
tags: ["MCP", "API", "AIAgent", "Ollama", "开源项目"]
image: "/images/reverse-api-engineer-v019/cover_16x9.webp"
---

开发自动化脚本时，最耗时的机械劳动往往是打开浏览器 DevTools、过滤接口、一条条复制 cURL 再手拼类型化客户端。截至 2026 年 12 月 25 日，**kalil0321/reverse-api-engineer**（`v0.19.0`，2026-12-23 发布）已在 GitHub 获得 **11,106 Stars**、**1,034 Forks**（`MIT` 协议，官网 `https://reverseapi.dev`），直接把“浏览公开网页”变成“生成 10 语言类型化客户端 + 可选 CLI 与 MCP Server”。

| 维度 | 核验信息（依据官方 README / v0.19.0 Release） |
| :--- | :--- |
| **仓库与版本** | `kalil0321/reverse-api-engineer` · `v0.19.0`（2026-12-23） |
| **开源协议** | `MIT`（Python 3.11+，PyPI 同步发布含 SHA-256） |
| **输出语言（10 种）** | Python、JavaScript、TypeScript、Go、Java、C#、PHP、Ruby、C、PowerShell |
| **支持后端（SDK）** | `claude`、`opencode`、`codex`、`cursor`、`copilot`、`hermes`、`agy`、`antigravity` |
| **新核心特性** | `--isolated` 本地 Ollama 脱敏、`generate_cli` / `generate_mcp`、`sdk: "agy"` |

![reverse-api-engineer v0.19.0 架构图](/images/reverse-api-engineer-v019/arch_16x9.webp)

## 一、三模式与“三合一”产物

1. **`manual` / `agent` / `engineer` 三模式**：既可手动操作浏览器录制，也可让 AI 代理自动驱动（Playwright MCP / Chrome MCP / Vercel `agent-browser` CLI），或基于历史 HAR 重新执行代码生成（`engineer <run_id>`）。
2. **顺手产出 CLI 与只读 MCP Server**：在 Python/JS/TS 模式下开启 `generate_cli` 和 `generate_mcp` 后，会在客户端旁边同步生成 `cli.<ext>` 与基于官方 stdio SDK 的 `mcp_server.<ext>`。**安全默认值得肯定**：MCP Server 默认**只读**，只有显式设置 `<PREFIX>_MCP_ALLOW_WRITES=1` 才放开写操作。
3. **双路 Antigravity 接入**：`sdk: "agy"` 直接走你本机已登录的 `agy` CLI（无需在工具里填 API Key）；`sdk: "antigravity"` 则走 Antigravity SDK 与 `GEMINI_API_KEY`。

## 二、`v0.19.0` 最关键的安全升级：`--isolated` 本地隔离

抓包文件中经常混入 Cookie、Token 和个人字段。开启 `"isolated": true`（或 `--isolated` / `RAE_ISOLATED=1`）后：
- 工具自行读取 HAR 并缩减为**纯结构**（方法、路由、字段名、值类型），先替换凭证与个人数值；
- 仅将脱敏结构单次发给本地 **Ollama**（如 `qwen3-coder:30b`），**拒绝云模型与远端 `ollama_base_url`**；
- 支持 `allowed_origins` 白名单过滤无关站点，并在写入前经过密钥扫描；
- **Fail-Closed 保护**：若 `config.json` 存在但损坏无法读取，会直接阻止所有运行（防止误绕过隔离要求）。

## 三、安装与 4 条真实边界

```bash
# 安装或升级
uv tool install reverse-api-engineer
# 或 pip install --upgrade reverse-api-engineer==0.19.0

# 仅对公开/授权站点运行本地隔离重构
reverse-api-engineer engineer --isolated <run_id>
```

**边界与合规提醒**：
1. **`chrome-mcp` 不保存 HAR**：因此这些运行无法用 `engineer <run_id>` 二次重建，需重新运行 `agent`。
2. **平台收紧**：因 `cryptography` 安全依赖升级，**不再支持 Intel macOS 与 32 位 Windows**；`--sandbox` 在 Windows 上不可用。
3. **隔离并非万能**：若小写用户名出现在 URL 路径或人名作为 JSON Key，结构化缩减仍可能保留它们，生成后务必人工审查。
4. **严守合规底线**：仅面向你拥有授权或站点允许的公开接口，遵守目标网站服务条款与频率限制。

你最想把哪个日常授权查询封装成只读 MCP 工具？欢迎评论区交流。