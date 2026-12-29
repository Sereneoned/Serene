---
title: "刷过的抖音宝藏视频翻半天找不到？开源纯本地只读工具，让 AI 一句话秒搜观看历史、理清吃灰收藏夹、离线转语音私信！"
published: 2026-12-13
description: "上周刷到一个超好用的教程或探店视频，忘了点赞也忘了博主叫啥，在观看历史里划到手酸都找不到？开源纯本地只读工具 douyin-readonly-mcp，给你的 AI 装上抖音记忆大脑：一句话找回刷过的视频、自动把吃灰几百条的收藏夹分类汇总、本地离线把长语音私信转文字，关掉抖音客户端也能查好友备注与粉丝团，代码里压根没写发消息和点赞接口！"
image: /images/douyin-readonly-mcp/cover.webp
tags:
  - 抖音
  - MCP
  - 效率神器
  - 开源项目
  - AI工具
  - 本地离线
category: 自研开源
---

你有没有过下面这几个抓狂瞬间？

- **上周刷到一个超神的教程、剪辑思路、宝藏探店或者神曲**，当时顺手划过去了，既忘了点赞也忘了博主叫啥，今天想用的时候翻观看历史划了几百条，看得眼睛发花还是找不到；
- **「我的收藏」里躺着三五百个吃灰视频**——做饭教程、旅行攻略、学习干货全混在一起，越攒越多，最后“收藏 = 永不再看”；
- **朋友在抖音私信里连发五六条 40 秒长语音**，你在工位或地铁上不想点开外放，过两天想找里面提过的店名或链接，又得把语音从头听到尾；
- **快年底了，想让 AI 帮你盘点一下 2026 年的抖音刷片画像、常看主播和粉丝团**，可又**绝对不敢把抖音账号、密码或者 Cookie 交给任何云端脚本或来路不明的插件**。

为了彻底解决这些高频小痛点，我开源了一款纯本地、严格只读的工具 **[douyin-readonly-mcp](https://github.com/Sereneoned/douyin-readonly-mcp)**（国内高速镜像：[Gitee 仓库](https://gitee.com/Sereneoned/douyin-readonly-mcp)）。

把它接上你正在用的 AI 助手（Antigravity、Claude Code、Codex、Cursor、Claude Desktop 等任何支持 MCP 的客户端）之后，你不用截屏、不用手动翻历史，**动动嘴就能让 AI 拥有你的本地「抖音只读记忆」**。

---

## 装完之后，普通人立刻能干这 4 件超爽的事

### 1. 忘了点赞和博主名？一句话从观看历史里秒揪出来

以前找一个三天前刷过的视频，你得在手机上不停往下划、靠封面瞎猜。现在只需要直接问 AI：

> “帮我找找我最近一周在抖音看过的、讲**本地 AI / 减脂鸡胸肉 / 杭州探店**的视频。”

AI 会直接从你同步到本地的观看历史与桌面端浏览记录里做关键词匹配，**1 秒把视频标题、博主和直达链接全部翻出来**。

### 2. 拯救吃灰收藏夹：把几百个收藏自动整理成“私人知识库”

把你的「我的收藏」和「我喜欢的」一次性交给 AI：

> “帮我把抖音收藏夹里的视频按**效率工具 / 美食探店 / 教程干货 / 旅行清单**自动分类，列一张带链接的速查清单。”

原本堆在 App 里吃灰的几百个短视频，几十秒就能变成一份结构清晰、可检索的个人资料库；趁着年底，你甚至可以让 AI 直接根据你的喜欢、收藏和观看历史，给你生成一份专属的 **《2026 抖音年度刷片画像》**。

### 3. 长语音私信本地离线秒转文字 + 一句话搜聊天上下文

不想外放听几十秒长语音？不用把语音上传到任何第三方云端 API。

项目内置了基于 `PyAV` + `sherpa-onnx`（`SenseVoiceSmall int8`）的**纯本地离线语音识别引擎**——自动把抖音私信里的长语音转成文字，并连同私信正文一起存进本地 SQLite 记忆库。以后只要说一句：

> “帮我搜一下抖音私信里之前谁发过那家重庆火锅的名字，顺便把前后几句聊天一起发我。”

几毫秒就能把语音转写内容和前后上下文完整还原出来。

### 4. 即使关掉抖音客户端、断网也能查好友备注与直播粉丝团

如果你电脑上装了抖音桌面端，哪怕此刻**没开抖音、甚至彻底断网**，AI 也能直接离线秒读你缓存的好友列表、互关状态、个人备注名、抖音号以及你加过的直播间粉丝团信息，完全零等待。

---

## 拆开看看：为什么它能做到“既免重登，又绝对安全”？

很多人听到“让 AI 读抖音”，第一反应都是担心：**会不会改我客户端？会不会偷 Cookie？会不会乱给别人发私信、点赞导致封号？**

这也是我在设计 `douyin-readonly-mcp` 时把安全边界写死在架构里的原因——整套系统采用**双层纯本地只读架构**：

![双层纯本地只读架构：不改客户端、不偷 Cookie、零写入接口](/images/douyin-readonly-mcp/architecture.webp)

### 第一层：纯 Python 离线直读抖音桌面端本地存储（`local_disk.py`）

抖音桌面端（`%APPDATA%\douyin`）会把联系人、主播资料、粉丝团和页面历史缓存在 Chromium 的 LevelDB / IndexedDB 与 Local Storage 中。

- 项目用纯 Python 手写了只读 LevelDB（`.ldb` SSTable + `.log` + Snappy）与 Blink/V8 Structured Clone 反序列化器，**纯文件只读、绝不写回任何字节**；
- 内置了敏感键硬过滤正则（`_SENSITIVE_RE`），在解析最底层直接丢弃所有匹配 `cookie / token / secret / csrf / ticket / session_id / passport / ttwid / auth / crypt / private_key / sign_data` 的字段，从根源上杜绝敏感凭据进入上下文。

### 第二层：复用本地 Chrome 原生调试通道（`live_bridge.py`）+ SQLite 本地镜像（`cache_store.py`）

因为抖音桌面端并不会把私信聊天记录、互动通知、喜欢、收藏与完整观看历史落盘，实时层采用了最克制的方案：

- **默认复用你正在用的本地 Google Chrome**（通过 `chrome://inspect/#remote-debugging` 生成的 `DevToolsActivePort` 建立单一持久连接）：**不弹新浏览器窗口、不用重新扫码登录**；首次连接时 Chrome 会弹出一次原生的 **Allow** 确认框，由你亲自授权；
- **严格隔离标签页**：代码严格限定只操作 `*.douyin.com` 域名下的标签页，绝不读取、跳转或关闭你浏览器里的任何其他个人网页（如确需独立环境，也可显式传 `use_isolated=true` 启动隔离配置）；
- **一次同步，本地永久秒查**：同步下来的会话、私信、通知、喜欢、收藏与观看历史会自动镜像到本地 `~/.douyin-readonly-mcp/douyin_cache.db`，之后的全文搜索、上下文回溯与互动统计全部离线毫秒级完成。

### 写死在代码里的 4 条安全红线

1. **天然零写入（16/16 严格只读）**：全仓库 16 个 MCP 工具全部声明 `readOnlyHint: true, destructiveHint: false`，代码库里**压根没有写**发私信、回复、点赞、评论、关注或删除的任何接口（已写入自动化单元测试校验）。
2. **零 Hook、零注入、零客户端修改**：绝不修改抖音二进制文件或 `app.asar`，绝不提取或伪造 Cookie / Token。
3. **零验证码绕过**：一旦抖音页面触发人机滑块或二次验证，桥接层会立刻返回 `blocked: true` 暂停执行，交由你在可见浏览器窗口手动完成。
4. **防提示词注入隔离**：所有外部私信正文、用户简介与视频描述均标记为不可信外部数据（`UNTRUSTED_DOUYIN_DATA`），防止恶意私信文本诱导 AI 误操作。

---

## 小白 3 步快速上手（Python 3.11+）

### 第 1 步：克隆仓库并安装依赖

```bash
# GitHub
git clone https://github.com/Sereneoned/douyin-readonly-mcp.git
# 国内高速镜像（Gitee）
git clone https://gitee.com/Sereneoned/douyin-readonly-mcp.git

cd douyin-readonly-mcp
pip install -r requirements.txt
```

*(离线语音转文字需要 `SenseVoiceSmall` 模型，放在 `~/.douyin-readonly-mcp/asr_models/` 下即可；如果你之前装过我的 `wechat-readonly-mcp` 或 `omni-im-readonly-mcp`，它会自动共享复用已有模型，无需重复下载！)*

### 第 2 步：把 MCP 服务接入你的 AI 客户端

在 Antigravity、Claude Code、Codex、Cursor 或 Claude Desktop 的 MCP 配置中添加：

```json
{
  "mcpServers": {
    "douyin-readonly": {
      "command": "python",
      "args": [
        "-u",
        "你的本地路径/douyin-readonly-mcp/server/mcp_server.py"
      ]
    }
  }
}
```

### 第 3 步：开启 Chrome 复用（查私信 / 收藏 / 观看历史时）

1. 在 Chrome 地址栏打开 `chrome://inspect/#remote-debugging`，开启远程调试；
2. 确保 Chrome 里已登录抖音网页版（`www.douyin.com`）；
3. 直接对 AI 说：「同步一下我最近的抖音收藏和观看历史，帮我按主题分类」——Chrome 弹出一次授权提示后点 **允许 (Allow)** 即可！

---

## 附：16 个严格只读工具一览

| 工具名 | 数据层 | 核心用途 |
| :--- | :--- | :--- |
| `douyin_status` | 双层 | 检查桌面端离线缓存、Chrome 实时状态、SQLite 镜像与离线语音就绪状态 |
| `douyin_login` | 实时层 | 连接本机 Chrome（免重登）或按需开启独立浏览窗口 |
| `douyin_list_contacts` | 离线 | 离线读取桌面端好友、备注名、互关与主播列表 |
| `douyin_resolve_user` | 离线 | 按备注 / 昵称 / 抖音号 / `sec_uid` 模糊查找联系人 |
| `douyin_get_live_info` | 离线 | 读取桌面端缓存的直播粉丝团与关注主播信息 |
| `douyin_list_sessions` | 实时+镜像 | 查看私信会话列表（支持筛选未读 / 关键词） |
| `douyin_get_messages` | 实时+镜像 | 按时间与消息类型读取私信，支持顺带离线转语音 |
| `douyin_search_messages` | 本地镜像 | 全文秒搜私信正文与语音转写内容 |
| `douyin_get_context` | 本地镜像 | 还原某条消息前后的完整聊天上下文 |
| `douyin_get_notifications` | 实时+镜像 | 读取点赞、评论、@我、新增关注等互动通知 |
| `douyin_get_likes` | 实时+镜像 | 读取「我喜欢的」视频列表 |
| `douyin_get_favorites` | 实时+镜像 | 读取「我的收藏」视频列表 |
| `douyin_get_history` | 双层 | 读取观看历史与桌面端离线浏览历史 |
| `douyin_get_image` | 媒体 | 本地缓存头像、封面或私信图片供 AI 直接识图 |
| `douyin_get_voice` | 离线 ASR | 使用本地 `SenseVoiceSmall` 离线转写语音/音频 |
| `douyin_get_stats` | 本地镜像 | 统计消息总量、类型分布与高频互动排行 |

---

如果现在给你接上这套本地抖音只读记忆，你最想先让 AI 帮你翻出哪类吃灰收藏，或者找回哪条刷过却死活想不起来的视频？欢迎在评论区聊聊！

- **GitHub 开源仓库**：https://github.com/Sereneoned/douyin-readonly-mcp
- **Gitee 国内镜像**：https://gitee.com/Sereneoned/douyin-readonly-mcp
- **个人博客首发（Serene）**：https://sereneoned.github.io/Serene/posts/douyin-readonly-mcp/
