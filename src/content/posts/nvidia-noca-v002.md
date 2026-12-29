---
title: "NVIDIA/NOCA v0.0.2 深度拆解：OpenShell 沙箱凭证隔离、OSWorld 88.1% 与 6 大实录演示"
published: 2026-12-28
description: "梳理 NVIDIA/NOCA v0.0.2（2026-12-23）的三层安全隔离架构、OSWorld/WebArena/MyPCBench 官方基准成绩、6 个官方实录任务及研究工具边界。"
category: "热点拆解"
tags: ["NVIDIA", "NOCA", "ComputerUse", "AIAgent", "开源项目"]
image: "/images/nvidia-noca-v002/cover_16x9.webp"
---

当 AI Agent 从“调用 API”跨入“直接操控桌面、浏览器和终端（Computer Use）”，两个现实问题立刻浮出水面：**误操作污染本机**，以及 **API 凭证暴露在 Agent 沙箱内**。截至 2026 年 12 月 25 日，**NVIDIA/NOCA**（`v0.0.2`，2026-12-23 发布，论文 `arXiv:2612.29645`）已在 GitHub 获得 **12,868 Stars**（`Apache-2.0`），给出了一套面向研究者与安全评估的三层隔离参考实现。

| 维度 | 核验信息（依据官方 README / v0.0.2 Release） |
| :--- | :--- |
| **仓库与版本** | `NVIDIA/NOCA` · `v0.0.2`（2026-12-23） |
| **开源协议** | `Apache-2.0`（第三方组件如 noVNC、pako 保留原协议） |
| **核心组件** | Go CLI + Python Agent（Pydantic AI，`ghcr.io/nvidia/noca`）+ 目标 VM HTTPS 控制器 |
| **沙箱底座** | NVIDIA OpenShell（约束文件系统与网络访问） |
| **论文与文档** | `arXiv:2612.29645` · `docs.nvidia.com/noca/docs/overview` |

![NVIDIA NOCA v0.0.2 架构图](/images/nvidia-noca-v002/arch_16x9.webp)

## 一、三层架构：把凭证留在沙箱之外

1. **Go CLI 与凭证路由**：负责创建/管理靶机 VM（Multipass 或 SSH）、拉起沙箱并路由模型请求，**上游 API 凭证留在沙箱外**。
2. **OpenShell 沙箱内的 Python Agent**：Planner、Executor、Assessor 分工协作，支持配置不同 OpenAI 兼容端点；可开启工具审批与人工反馈。
3. **目标 VM 上的 HTTPS 服务**：独立提供屏幕、浏览器与终端控制器，与 Agent 沙箱分离；所有动作事件落盘，支持 `noca task events --after <seq>` 增量拉取。

## 二、官方公开基准成绩

下表照录官方 README（括注为含部分得分口径）：

| 基准 | 模型 | 任务数 | 指标与结果 |
| :--- | :--- | ---: | :--- |
| **OSWorld 1.0** | Claude Opus 5.5 | 360 | **88.1% (90.8%)** |
| **OSWorld 2.1** | Claude Opus 5.5 | 108 | **44.4% (83.0%)** |
| **WebArena-Verified** | Claude Opus 5.5 | 678 / 812 | **76.4%** |
| **MyPCBench** | Claude Opus 4.8 | 184 | **63.6%**（满分任务） |
| **MyPCBench** | GPT-5.6-sol | 184 | **60.3%**（满分任务） |
| **WeaveBench** | Claude Opus 4.7 | 114 | **42.1%**（≥ 0.80） |

官方同时给出了 6 段真实录屏演示：8 台 VM 并行调度、单张街景照片读路牌定位、双人多段火车票预订、看 CAD 视频在 **SolveSpace** 重建 3D 零件、在 **Overleaf** 并发处理合作者批注，以及在 **KiCad** 给心率监测板补齐模拟前端芯片并走铜线。

## 三、`v0.0.2` 关键工程更新与使用边界

`v0.0.2` 新增了面向部分 Qwen、DeepSeek、Kimi、GLM、Gemma、Nemotron 与 Inkling 版本的自动模型兼容配置（`noca sandbox config set/view/reset`）、仓内 **Codex harness** 与 Docker 镜像、增量事件轮询（`--after <seq>`），以及 X11 重绘等待与截图坐标映射修复。

**三条诚实边界**：
1. **不附带模型权重**：必须自备 OpenAI 兼容模型接口。
2. **定位为实验性研究工具**：需要准备 OpenShell 沙箱与独立目标虚拟机，并非面向普通办公用户的零配置桌面软件。
3. **Traces 数据集受限**：README 引用的 Hugging Face `OSWorld-NOCA-Traces` 数据集当前仍处于访问受限状态。

## 四、结语

NOCA 最具参考价值的不是几段炫技视频，而是把“凭证隔离、沙箱策略、人工审批与增量审计”工程化地拆进了计算机使用代理里。你更看好沙箱虚拟机路线，还是本机直控路线？欢迎交流。