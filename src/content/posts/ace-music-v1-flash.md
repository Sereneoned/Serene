---
title: "本地免费 AI 写整首歌：ACE-Music V1 Flash v0.3.2 静态审计、4.4 秒流式出声解析与多显卡基准汇总"
published: 2026-12-22
description: "不想再为 AI 写歌每月交订阅费、等云端排队？开源音乐引擎 ACE-Music-V1-Flash（v0.3.2，Apache-2.0，6,633 Star）支持本地常驻推理、200 条离线预设、前缀锁定局部重生成与 SheetSage2 乐谱导出。RTX 5090 官方流式口径 4.4 秒先出前奏、24.1 秒完成约 3 分钟整首。本文区分本地静态审计与官方基准数据，完整记录 SHA-256、PE32+ 导入表、CLI 命令面与硬件门槛。"
image: /images/ace-music-v1-flash/cover.webp
tags:
  - ACE-Music
  - AI音乐
  - 本地部署
  - 开源项目
  - 效率工具
  - 音频生成
category: 热点拆解
---

如果你经常给短视频找配乐，或者想用 AI 生成一首带主歌副歌的完整歌曲，通常会被三件事劝退：

- **月费与额度限制**：云端音乐生成平台普遍按月订阅、按点数扣费，反复抽卡调试风格时额度消耗很快；
- **排队与联网依赖**：高峰期等待时间拉长，一旦断网或服务波动就没法继续干活；
- **后期不可控**：整首曲子中只有后半段不满意时，不少工具只能整首重新生成，也缺少可直接编辑的乐谱导出。

近期在 GitHub 上关注度上升较快的开源项目 **[ACE-Music/ACE-Music-V1-Flash](https://github.com/ACE-Music/ACE-Music-V1-Flash)**（**6,633 Star**，**Apache-2.0** 协议，版本 **v0.3.2**）主打的正是“把完整音乐工作台搬回本地电脑”。

本文严格区分两类信息口径：

- **本地实测**：在 Windows 11 x64 环境下载 `v0.3.2` 官方发行包，执行 **SHA-256 校验、PE32+ 导入表检查、CLI 帮助与硬件探测**（未下载约 13 GB 模型权重，未跑本地推理测速）；
- **官方测试**：项目仓库 `docs/RESULTS.md` 公开的多硬件流式耗时、`WildSongBench` 评测与榜单成绩。

---

## 核心指标速览

| 维度 | 实测 / 官方口径 | 来源说明 |
| :--- | :--- | :--- |
| 项目与协议 | `ACE-Music-V1-Flash` **v0.3.2**，**6,633 Star**，`Apache-2.0` | GitHub 仓库信息 |
| Windows 主包大小 | `acemusic-windows-amd64.zip`（**4.50 MB**，`4,722,327 B`） | **本地实测** |
| 解压主程序 | `acemusic.exe`（**10.55 MB**，`11,064,832 B`，PE32+ `x86_64`） | **本地实测** |
| 第三方 DLL 依赖 | **0 个**（仅导入 Windows 系统 / CRT / `bcrypt` / `ws2_32`） | **本地实测** |
| 离线内置预设 | **200 条**多语言提示词预设（断网可用） | **本地实测 CLI** |
| RTX 5090 流式耗时 | **4.4 秒**先听前奏（边算边播）/ **24.1 秒**写完约 3 分钟整首 | **官方测试**（模型常驻内存） |
| WildSongBench (192 题) | **83.28**（对比 Suno v6：`82.54`；Mureka 9：`83.94`；YuE2：`81.19`） | **官方测试** |
| 磁盘与显存门槛 | 权重约 **13 GB**，建议 **≥ 8 GB 显存**（无独显可回退 CPU，速度较慢） | 官方文档 + 本地 `hardware` 回执 |

---

## 一、先说清容易看混的两个数字：4.4 秒 vs 24.1 秒

不少介绍文章把这两个数字写成 `4.4s → 24.1s`，读者容易误解成“生成时间变长了”。实际上它们测量的是**同一首约 3 分钟（188 秒）歌曲生成过程中的两个时间节点**（模型已预热常驻内存）：

- **4.4 秒（首段出声 / Time to First Audio）**：点击生成后，因为采用 **30.72 秒流式窗口**边算边播，**4.4 秒**就可以从耳机里听到前奏和第一段旋律，不用干等到整首渲染完；
- **24.1 秒（整首完工 / Full Song Done）**：后台继续把整首约 3 分钟的歌曲全部计算完成并落盘，总共只花了 **24.1 秒**，约合 **7.8× 实时速度**。

![ACE-Music V1 Flash 架构与数据流图](/images/ace-music-v1-flash/architecture.webp)

从整体架构看，它把编曲规划与音频合成拆成常驻多任务流水线：

1. **输入与预设层**：自然语言描述、歌词，或从内置 200 条多语言预设起步（支持中 / 英 / 日等语言）；
2. **Looped 2B 规划与扩散层**：通过循环架构的 2B 语言模型规划曲式、节拍与和弦，再交给 DiT 音频生成模块输出；
3. **30.72 秒流式窗口层**：边算边播，模型权重常驻内存，多任务切换时无需反复重载；
4. **编辑与导出层**：支持 `retake`（锁定满意的前奏、重做后半段）、一键翻唱风格迁移、音频入库管理，以及通过 **SheetSage2** 识别旋律与和弦并导出可编辑乐谱。

---

## 二、Windows 11 本地静态审计：SHA-256、PE32+ 与 DLL 导入表

在安装后台服务前，我直接下载了 `v0.3.2` 的两个 Windows 发行压缩包并做了静态校验。

### 1. 压缩包校验回执

| 发行资产 | 字节大小 | 实测 SHA-256 | 包内文件数 |
| :--- | ---: | :--- | ---: |
| `acemusic-windows-amd64.zip` | `4,722,327 B`（4.50 MB） | `c476960e47935408309f48ba114c11283d430b8120856990b6b7d4a9c5c31154` | 1（`acemusic.exe`） |
| `acemusic-cpp-windows-x64-cpu.zip` | `5,525,539 B`（5.27 MB） | `70491e70596da70ab07ff265cca004e6442b19ed7ee6849ddc1484e304621620` | 8（3 个 exe + 4 份许可 + 目录项） |

### 2. PE32+ 二进制与依赖审计

| 二进制文件 | 文件大小 | 格式 / 架构 | 导入表 DLL 数 | 第三方 DLL |
| :--- | ---: | :--- | ---: | ---: |
| `acemusic.exe` | `11,064,832 B`（10.55 MB） | PE32+ / `0x8664` | 17 | **0** |
| `acemusic-audio.exe` | `1,656,320 B` | PE32+ / `0x8664` | 13 | **0** |
| `acemusic-lm.exe` | `7,616,512 B` | PE32+ / `0x8664` | 17 | **0** |
| `llama-quantize.exe` | `4,609,024 B` | PE32+ / `0x8664` | 15 | **0** |

`acemusic.exe` 的导入表全部为系统与标准运行库（`ADVAPI32.dll`、`KERNEL32.dll`、`VCRUNTIME140.dll`、`WS2_32.dll`、`bcrypt.dll`、`bcryptprimitives.dll`、`ntdll.dll` 及 `api-ms-win-crt-*` 系列），未捆绑可疑第三方动态库。CPU 包内也随附了 `acestep.cpp.LICENSE`、`cpp-httplib.LICENSE`、`LICENSE-jsonhpp`、`llama.cpp.LICENSE` 四份许可证文件。

### 3. 本地 CLI 与硬件探测回执

执行 `acemusic.exe --version` 与 `acemusic.exe hardware` 得到如下输出（未启动任何模型下载或后台服务）：

```text
acemusic 0.3.2 (ACE Music V1 Flash)

System    windows x86_64
Memory    32 GiB
GPU       none found (nvidia-smi did not answer, no AMD adapter is listed)

No configuration is chosen automatically for this computer; the service uses its defaults.
```

从 `--help` 可以看到，它的命令行覆盖了从环境准备到曲库编辑的完整工作流：

- **环境与服务**：`setup`（基于 `uv` 准备 Python 环境）、`hardware`、`download`、`serve`、`service`、`ps`、`update`
- **生成与控制**：`run`、`plan`、`pause`、`resume`、`stop`、`retake`（保留前缀并重做后半段）
- **预设与曲库**：`examples`（内置 200 条离线预设）、`prompt`、`list`、`show`、`upload`、`edit`、`export`
- **乐谱与压测**：`score`、`sheetsage2`、`profile`

---

## 三、官方基准汇总：多显卡速度与音质评测

以下数据全部来自官方公开的 `docs/RESULTS.md`（测试条件：模型已预热常驻内存，生成约 188 秒完整曲目）：

### 1. 多硬件流式速度对比

| 硬件平台 | 显存 / 内存 | 首段出声（边算边播） | 完成约 3 分钟整首 |
| :--- | :--- | ---: | ---: |
| RTX 5090 | 32 GB VRAM | **4.4 秒** | **24.1 秒** |
| RTX 4090 | 24 GB VRAM | 5.9 秒 | 35.9 秒 |
| RTX 3080 Ti | 12 GB VRAM | 6.9 秒 | 52.1 秒 |
| RTX 5060 Laptop | 8 GB VRAM | 12.0 秒 | 103.2 秒 |
| Apple M5 Max | 统一内存 | 10.7 秒 | 约 55 秒（约 3m40s 曲目） |

即便是在 8 GB 显存的笔记本显卡上，12 秒也能开始试听前奏，1 分 43 秒就能完成一首完整歌曲；如果只是做 30 秒到 60 秒的短视频 BGM，实际等待还会更短。

### 2. 综合分与人声榜单

| 模型 | WildSongBench（192 题综合分） | 类型 |
| :--- | ---: | :--- |
| Mureka 9 | 83.94 | 云端商业 |
| **ACE-Music V1 Flash** | **83.28** | **本地开源（Apache-2.0）** |
| Suno v6 | 82.54 | 云端商业 |
| YuE2 | 81.19 | 开源 |

此外，在 `2026-12-03` 的 Hosted v1 Artificial Analysis Vocal 榜单上，它以 **Elo 1158** 排在首位（口径注：官方记录的为托管版 v1 人声榜成绩，本地量化或低显存配置可能存在细微听感差异）。

---

## 四、Windows 快速上手命令

官方在 `v0.3.2` 提供了直接可用的一行安装脚本（兼容 PowerShell 5.1 与 PowerShell 7）：

```powershell
# 1. 下载校验 acemusic.exe，准备 Python 环境并拉取当前硬件所需模型权重
irm https://github.com/ACE-Music/ACE-Music-V1-Flash/releases/latest/download/install.ps1 | iex

# 2. 如果只想先检查本机硬件识别情况，不启动推理
acemusic hardware

# 3. 离线浏览内置的 200 条提示词预设
acemusic examples

# 4. 生成第一首歌并导出为 FLAC
acemusic run "Warm jazz piano, late night rain, lo-fi drums" -o piano.flac

# 5. 如果对前半段满意、想重做后半段，使用 retake 保留前缀
# acemusic retake <song_id> ...
```

安装脚本本身支持 `-Rollback` 回滚上一个 CLI 版本，也支持 `-Archive acemusic-windows-amd64.zip` 离线校验安装主程序。

---

## 五、客观适用边界：谁适合装，谁先别折腾

在决定下载约 13 GB 模型前，建议先对照下面三条边界：

1. **磁盘与显存门槛**：模型权重约占 **13 GB** 磁盘空间，流畅体验建议 **≥ 8 GB 独立显卡显存**（或高规格 Apple Silicon 统一内存）；
2. **纯 CPU 可运行但偏慢**：在无 NVIDIA / AMD 独显的轻薄本或台式机上（就像本次审计环境），程序不会自动匹配 GPU 配置，回退 CPU 耗时明显长于上表数据；
3. **本机未覆盖主观听感对比**：本次工作聚焦于静态安全审计、CLI 命令面核验与官方数据交叉整理，实际人声咬字、编曲细腻度建议拿到自己常用风格提示词后，用 `acemusic profile` 与试听对比为准。

---

## 相关链接

- **官方开源仓库**：[ACE-Music/ACE-Music-V1-Flash](https://github.com/ACE-Music/ACE-Music-V1-Flash)
- **官方基准说明**：[docs/RESULTS.md](https://github.com/ACE-Music/ACE-Music-V1-Flash/blob/main/docs/RESULTS.md)
- **发行版本**：[v0.3.2 Releases](https://github.com/ACE-Music/ACE-Music-V1-Flash/releases)
