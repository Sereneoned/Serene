---
title: "2026 年爬虫入门教学：别再从 requests + BeautifulSoup 死磕了，现代数据采集的 8 条工程化法则（含 AWS WAF 原理解析与可运行代码）"
published: 2026-12-06
description: "结合数万级批量归档任务的真实工程实践，写给 2026 年开发者的现代爬虫入门教学：先看懂 CloudFront + AWS WAF 四层边缘风控逻辑，再系统掌握 Playwright 持久化混合引擎、懒加载标签页、魔数校验与原子落盘、四分类异常状态机、两级熔断冷却、网络链路治理与水平分片补漏，文末附 3 套可直接运行的 Node.js 核心模板。"
image: /images/posts/web-scraping-primer-2026-cover.webp
tags:
  - 爬虫教程
  - Playwright
  - AWS WAF
  - 数据采集
  - 工程架构
  - Node.js
category: 工程实战
---

如果你在 2026 年打开搜索引擎学爬虫，前几页大概率还是十年前的老套路：`pip install requests bs4`，抓个静态电影榜单，加一句 `time.sleep(1)` 就算“入门成功”。

可只要你真正把这套代码搬到真实业务里——不管是批量采集公开文档、归档已授权的学术/企业资料，还是构建 AI 知识库语料——往往跑不到 20 条就会撞墙：**前端全靠 JS 渲染、返回 `HTTP 202` 无感挑战页或 `HTTP 200` 软限流页、一个慢请求把整个并发池卡死、中途断网重跑全白干、浏览器跑一小时内存直接爆掉……**

2026 年的现代爬虫，早就不再是“拼凑几行正则表达式”的小脚本，而是一门融合了**现代云端风控认知、浏览器自动化、异步并发流控、容错状态机、网络链路治理与数据一致性**的小型分布式系统工程。

本文结合一套真实跑过数万级批量文件归档任务的工程化架构，先带你**看懂以 CloudFront + AWS WAF 为代表的现代站点四层风控机制**，再拆解从第 1 条稳稳跑到第 50,000 条的 **8 条核心工程策略**，最后附上 **3 套经实测验证可直接运行的 Node.js + Playwright 核心代码模板**。

---

## 一、 范式转移：2026 年为什么不再推荐“纯 HTTP 硬刚”？

先看一张最直观的新旧范式对比表：

| 维度 | 传统入门范式（2016–2020） | 现代工程范式（2026） |
| :--- | :--- | :--- |
| **核心驱动** | 纯 HTTP 库（`requests` / `urllib`） | **真实浏览器持久态（Playwright Persistent Context）+ 复用会话的轻量 HTTP** |
| **防线认知** | 以为只是“封 IP + 校验 User-Agent” | **理解 TLS JA3/JA4、Bot Control、HTTP `202` 无感挑战与源站会话风控** |
| **登录与鉴权** | 手动抓包复制 Cookie 写进代码，过期即崩 | **本地持久化 Profile + 人工登录 + 失效检测与优雅接管（HITL）** |
| **任务获取** | 单一请求路径，拿不到就报错 | **离线预解析 + 四级降级采集链路（API → 响应拦截 → DOM → 交互事件）** |
| **异常处理** | 一个 `try/except` 统一重试 3 次 | **四分类异常状态机（硬缺失 / 孤立超时 / 限流信号 / 会话失效）** |
| **并发控制** | 盲目拉高线程池数量 | **错峰爬坡（Ramp-up）+ 节奏间隔 + 两级熔断冷却（单槽 → 全局）** |
| **数据落盘** | `open(path, 'wb').write()` 直接写 | **内容魔数校验 + 临时文件原子 `rename` + 以磁盘产物为准断点续传** |
| **工程交付** | 命令行黑框跑完听天由命 | **可视化控制面板 + 离线 `--self-check` 自检 + 脱敏实时可观测日志** |

在 2026 年，真正高效的采集架构并不是“全用浏览器（太慢太吃内存）”或“全用纯 HTTP（维护成本极高）”，而是 **“浏览器管身份与兜底，轻量请求管高吞吐”的混合架构**：

![2026 现代爬虫混合采集与容错架构图](/images/posts/web-scraping-primer-2026-arch.webp)

---

## 二、 先看懂现代防线：以 AWS WAF + CloudFront 为例的四层纵深风控

很多新手一上来就写脚本，遇到 `202`、`403`、`418`、`429` 或者“明明换了 IP 还是被拒”就一头雾水。其实只要先读懂现代云原生站点（如 **Amazon CloudFront + AWS WAF**）是如何做流量分层的，后面所有的爬虫工程设计瞬间就全通了。

现代高价值站点的边缘风控早已不是“单靠封 IP”，而是一条**四层逐级收紧的信号漏斗**（关于防守方配置与细粒度规则，可延伸阅读我的前一篇专题文章：[深入理解 AWS WAF 与 CloudFront 多层风控机制](https://sereneoned.github.io/Serene/posts/aws-waf-cloudfront-defense/)）：

![AWS WAF + CloudFront 四层纵深风控流水线架构图](/images/posts/aws-waf-cloudfront-arch.webp)

### 每一层到底在看什么？对 2026 爬虫设计有什么直接启示？

1. **第 1 层：TLS 指纹（JA3 / JA4）与 ASN 自定义速率桶**  
   HTTPS 握手阶段的 `Client Hello` 报文会暴露客户端底层 TLS 库的版本、加密套件与扩展序列（计算为 **JA3 / JA4 指纹**）。AWS WAF 的 Rate-Based Rule 支持按 `JA3Fingerprint`、`JA4Fingerprint` 或 `ASN`（机房自治系统号）独立聚合计数——**哪怕把 `requests` 流量摊到几百个不同 IP 上，只要底层都是同一个非浏览器 TLS 栈，依然会被归进同一个速率桶限流**。  
   - **工程启示**：与其费尽心思去魔改底层 TLS 补丁，不如直接使用本机真实的 Chrome/Edge 持久态环境，并保持环境基线稳定、不随意伪造冲突字段。
2. **第 2 层：Bot Control 的两级识别（Common vs Targeted）**  
   - `Common` 级识别显式自报身份的常规脚本、基础请求头异常与已知爬虫 IP；
   - `Targeted` 级叠加客户端遥测、浏览器行为启发式与机器学习异常模型（`TGT_` / `TGT_ML_`），且支持**“只打 `Label`、交由后续规则按业务路径分层处置”**（列表页相对宽松，高成本搜索/导出/下载端点严格收紧）。
3. **第 3 层：HTTP `202` 无感挑战（`x-amzn-waf-action: challenge`）与 `aws-waf-token`**  
   很多新手抓包看到 `HTTP 202 Request Accepted` 以为“请求被受理成功了”，其实恰好相反：当请求缺少有效 `aws-waf-token` 时，AWS WAF 会在边缘直接截断（根本不打到源站），下发一段轻量 JS 挑战脚本执行 PoW 与环境遥测，真实浏览器完成后才会换取加密签名的 `aws-waf-token` 并自动重试原请求。  
   - **工程启示**：在采集代码里必须把 **`HTTP 202` 与 `403 / 418 / 429` 一同归类为限流/挑战信号**；绝不要用无 JS 执行能力的工具死循环猛轰 `202` 端点。
4. **第 4 层：Token Reuse（跨 IP/ASN 复用检测）与源站会话级风控**  
   AWS WAF 内置了 `TGT_TokenReuseIp` 与 `TGT_TokenReuseAsn` 规则——专门监测**同一个签名令牌在短时间内被多个 IP 或多个 ASN 并发回放**。即便过了边缘 WAF，源站业务网关还会按登录态 `Session ID` / 账号配额做最后一道防线，触发后常返回 `429 Retry-After`、非标准状态码 `418` 或跳转到 `HTTP 200` 软拒绝页。  
   - **工程启示**：这就是为什么**“单个登录会话一边高频狂刷、一边每秒乱切跨国 IP”反而死得最快**！正确做法是**把速率稳压在触发线以下 + 遵守 `Retry-After` + 需要扩容时做通道与会话完全隔离，遇到验证挑战时优雅暂停交由人工处理**。

---

## 三、 策略 1：持久化真实浏览器 + 懒加载标签页（兼顾真实性与吞吐）

很多新手刚接触 Playwright 时会踩两个极端坑：
- **坑 A**：每次运行都开一个无痕临时浏览器，每次都要重新登录，还到处拼凑各种“魔改指纹脚本”，结果 UA、时区、语言彼此打架，反而更容易触发异常。
- **坑 B**：开 8 个并发就一上来打开 8 个重型网页标签页，跑几百条后 Chromium 内存涨到十几个 GB，整台机器卡死。

### 正确的 2026 做法：三板斧

1. **真实浏览器 + 持久化配置目录（Persistent Context）**：通过 `launchPersistentContext(profileDir, ...)` 绑定独立目录，保留正常的 Cookie、缓存与登录态。**不篡改浏览器指纹**，反而建立一份**浏览器身份一致性基线（Identity Baseline）**——启动时核对 `userAgent`、`language`、`platform`、`timeZone` 是否与上次基线一致，发生意外漂移时主动提醒。
2. **快路径直连 + 标签页“懒加载”（Lazy Tab Creation）**：Playwright 的 `context.request` 自动共享当前浏览器上下文的 Cookie 与代理配置。已知直达端点时，优先用 `context.request.get()` 拉取，**连标签页都不用开**；只有直连拿不到有效内容、需要解析动态页面或处理会话恢复时，才通过 `ensureWorkerPage()` 按需创建标签页。
3. **标签页定期回收 + “最后一张标签页保护锁”**：长跑任务中，单个标签页复用超过一定次数（例如每处理 25 个任务）就主动关闭重建，防止 Chromium 内存泄漏；关闭前加一个**原子级“最后一张标签页保护（Last-Tab Guard）”**——确保浏览器里始终至少保留 1 个存活标签，避免把整个浏览器上下文连带会话一起误关。

---

## 四、 策略 2：离线预解析 + 四级降级采集链路

新手最容易把“找链接”和“下资源”耦合在一个循环里：每抓一条都要先去搜索页搜一遍、等 3 秒、点详情页、再点下载——80% 的时间与请求配额全浪费在冗余页面跳转上了。

### 1. 先做离线预处理（把 3 次请求压成 1 次）
开工前，先把待采集清单（如 CSV）做两件事：
- **规范化去重与校验**：提前检查必填字段是否完整，避免跑到第 8,000 条因为一行脏数据崩掉；
- **建立本地映射缓存**：能通过规则推导或一次性预解析出的直达 ID，全部落盘成 JSON 缓存。运行阶段直接拼目标资源 URL，省掉搜索页和详情页两跳。

### 2. 四级降级采集链路（Cascade Fallback）
真实网站的资源分发往往不统一，把单条采集函数设计成**从轻到重的四级降级**：
1. **L1 轻量接口直取**：`context.request.get(url, { headers: { Referer } })` 直拉，吞吐最高；
2. **L2 预览壳与网络响应监听**：打开预览页前，先注册 `page.waitForResponse()` 监听目标 `Content-Type`（如 `application/pdf`），同时扫描页面里的 `iframe[src]` / `embed[src]`；
3. **L3 DOM 候选提取与打分**：筛选页面中所有链接与按钮，**用打分函数排序并排除干扰项**（比如同样带 `Download` 的“下载引用格式”按钮）；
4. **L4 真实点击并发竞态（`Promise.race`）**：点击按钮后用 `Promise.race` 同时等待 `download` 事件、目标 `response` 事件与新弹窗 `popup` 事件，谁先命中就收谁。

---

## 五、 策略 3：绝不相信 `HTTP 200`——魔数校验与原子落盘

真实世界里，服务端经常返回 **状态码 `200 OK`，但正文是一段 HTML 报错页、登录引导页或软限流提示页**。只看 `response.ok()` 就落盘，最后磁盘里会混进大量“假文件”。

### 必须落实的 3 条落盘铁律

1. **内容真伪校验（魔数 + 最小体积 + 软限流检查）**：抓取二进制文件时校验文件头魔数（例如 PDF 必须以 `%PDF-` 开头）和最小合理体积（如 `>= 1024` 字节）；校验失败时顺手扫描前 4 KB 文本，若命中限流/拒绝关键词，立刻按限流信号处理而非静默丢弃。
2. **原子落盘（Temporary `.part` + `rename`）**：永远先写带 PID 与随机后缀的临时文件，验证无误后再原子 `rename` 到最终目标路径——中途断电或强杀进程，目标目录永远 **0 残缺脏文件**。
3. **以磁盘真实产物为断点续传唯一真相源**：启动时扫描输出目录建立内存集合（并校验魔数），自动从最早缺失的那一条续传；JSON 报告采用**防抖 + 串行化原子刷盘**（如每 20 条或每 10 秒写一次），既降磁盘 I/O，也避开 Windows 杀毒软件短时占用引发的高频 `EPERM`。

---

## 六、 策略 4：四分类异常状态机（别再一把梭重试）

把所有错误同等对待，是新手爬虫最容易卡死或触发风控的根源。一个成熟的采集 Worker，必须把异常严格拆成 **4 类**，每类走完全不同的处置分支：

| 异常分类 | 典型触发信号 | 正确处置策略 |
| :--- | :--- | :--- |
| **1. 硬缺失** | `HTTP 404`、明确无此资源 | 直接记入失败报告并跳过，绝不浪费重试配额 |
| **2. 孤立超时/断流（Stall）** | `Timeout`、`ECONNRESET`、读 body 卡死 | 给整条任务和 `response.body()` 都套看门狗；**单条孤立超时仅短停 3~4s 快重 1 次**，还卡就放过记缺口；仅当多并发集体超时才判定链路拥堵 |
| **3. 限流/边缘挑战（Throttled）** | `202` / `403` / `418` / `429` / `200` 软拒绝页 | 优先遵守 `Retry-After` 响应头，先单槽冷却，达阈值立刻全局熔断冷却 |
| **4. 会话失效（Auth Loss）** | 页面顶部登录态消失 / 连续无权访问 | 全局锁暂停全部并发，优先优雅恢复，需验证时置顶浏览器**交由人工接管（HITL）** |

---

## 七、 策略 5 & 6：两级熔断冷却 + 网络链路治理

### 1. 为什么“并发开越高，往往跑得越慢”？
- **单出口带宽被均分**：出口带宽固定时，并发翻倍意味着单条连接带宽减半，大文件更容易撞上超时红线，引发连锁重传；
- **尖峰击穿速率阈值**：高并发在 1 分钟内把限流桶打爆，触发长时间冷却，算上发呆时间，总体均速反而不如中低并发匀速稳跑。

因此要配齐三件套：**错峰启动（Ramp-up Stagger）** + **平滑间隔（Pacing Delay）** + **两级冷却控制器（单槽局部冷却 → 全局熔断冷却；低并发下自动切换为连续异常 `Fault Streak` 计数模式）**，全局冷却结束后同样错峰唤醒，杜绝“惊群效应”。

### 2. 网络与代理链路治理的 5 条铁律
1. **浏览器与 `context.request` 代理一致性**：确保页面导航与轻量请求统一走上下文代理，避免流量分裂；
2. **控制面与数据面解耦**：浏览器只连固定本地代理端口，链路调度在控制面平滑完成，不重启浏览器、不丢会话；
3. **切链路后清理旧长连接（Connection Draining）**：HTTP/2 与 Keep-Alive 会复用旧 TCP 隧道，切完上游路由必须主动关闭发往目标域名的存量连接，新请求才会真正生效；
4. **延迟分层探测 + LRU 公平调度 + 慢节点临时隔离**：过滤非代理噪音项与超远高延迟区域；并发小批探测延迟（如 `≤ 450ms` 快节点优先，`> 850ms` 或超时的节点进 10 分钟临时冷却池）；用 **LRU（最久未用优先）** 代替纯随机抽签，让每条链路都有充裕的休息周期；
5. **全组超时回滚保护**：如果整批十几个候选节点同时测活超时，大概率是本机 Wi-Fi/DNS 瞬断，自动撤销本次批量拉黑，防止误杀整个链路池。

---

## 八、 策略 7 & 8：水平分片、补漏闭环与生产级运维

当采集规模从几百条涨到几万条（数十 GB）时：
- **水平分片 + 多通道完全隔离**：不要单进程死怼 32 并发，而是把清单按行号切成 **0 重叠分片**，交由多机或本机多套**完全隔离的通道（独立清单 + 独立浏览器 Profile + 独立本地代理端口与链路池）**并行稳跑；
- **看懂续传期的“开局假慢”**：已完成 90% 的分片重启续传时，前几分钟均速看似很低，其实是在快速跳过已有文件并集中啃旧缺口；一旦跨入全新区速率就会迅速拉升；
- **最终对账补漏闭环（Reconciliation Loop）**：主轮跑完后做一次集合求差（`总清单 − 磁盘有效产物并集`），把极少数漏网项导出成一份小体积 `retry.csv`，调低并发、放宽超时跑一轮精细补漏，往往能把完整率从 98% 拉到 **99.9%+**；
- **生产级运维三件套**：内置**离线 `--self-check` 自检**（不打开浏览器、不联网，1 秒跑完核心断言）、**优雅停机（Graceful Shutdown）**（通过 `__STOP__` / `SIGINT` 原子收尾并正常关浏览器保护 Profile）、**双速率可观测与脱敏日志**（近 60 秒实时速率 + 全局均速，自动剥离 ANSI 控制符与潜在 Cookie/Token 敏感字段）。

---

## 九、 可直接运行的 3 套现代爬虫核心代码模板（Node.js + Playwright）

以下 3 段精简模板均已按 Node.js ESM 语法实测通过，可直接拼装成你的 2026 现代爬虫脚手架（需先安装 `npm i playwright`）。

### 模板 1：持久化真实浏览器 + `context.request` 快路径 + 懒加载标签页（含 Last-Tab Guard）

```javascript
// hybrid_crawler_core.mjs
import { chromium } from 'playwright';
import path from 'node:path';

export async function withTimeout(promise, ms, message) {
  let timer;
  try {
    return await Promise.race([
      promise,
      new Promise((_, reject) => {
        timer = setTimeout(() => reject(new Error(message)), ms);
      }),
    ]);
  } finally {
    clearTimeout(timer);
  }
}

export async function createHybridRunner({ profileDir, proxyServer = '', tabRecycleEvery = 25 }) {
  const context = await chromium.launchPersistentContext(path.resolve(profileDir), {
    channel: 'chrome', // 使用本机真实 Chrome，不魔改指纹
    headless: false,
    acceptDownloads: true,
    proxy: proxyServer ? { server: proxyServer } : undefined,
  });

  // 懒加载 + 定期回收 + Last-Tab Guard，避免内存泄漏或误关整个浏览器
  async function ensureWorkerPage(tabState) {
    if (tabState.page && !tabState.page.isClosed() && tabState.uses < tabRecycleEvery) {
      return tabState.page;
    }
    const fresh = await context.newPage();
    if (tabState.page && tabState.page !== fresh && !tabState.page.isClosed()) {
      const alive = context.pages().filter((p) => !p.isClosed() && p !== tabState.page);
      if (alive.length >= 1) await tabState.page.close().catch(() => {});
    }
    tabState.page = fresh;
    tabState.uses = 0;
    return fresh;
  }

  // 快路径：直接复用浏览器 Cookie 与代理拉取资源（零渲染开销）
  async function fetchFast(url, { referer = '', timeoutMs = 45_000 } = {}) {
    const resp = await context.request.get(url, {
      timeout: timeoutMs,
      maxRedirects: 5,
      headers: referer ? { Referer: referer } : undefined,
      failOnStatusCode: false,
    });
    const status = resp.status();
    // 把 AWS WAF 202 无感挑战与 403/418/429 一并归类为风控/限流信号
    if ([202, 403, 418, 429].includes(status)) {
      return { kind: 'throttled', status, headers: resp.headers() };
    }
    if (!resp.ok()) return { kind: 'http_error', status };
    const body = await withTimeout(resp.body(), timeoutMs, `Body read timeout (${timeoutMs}ms)`);
    return { kind: 'ok', status, body, headers: resp.headers() };
  }

  return { context, ensureWorkerPage, fetchFast };
}
```

### 模板 2：魔数校验 + 软限流正文识别 + `.part` 原子落盘 + 磁盘断点续传

```javascript
// atomic_store.mjs
import fs from 'node:fs/promises';
import path from 'node:path';

const SOFT_BLOCK_RE = /too many requests|rate limit|access denied|x-amzn-waf-action|请稍后再试/i;

export class ThrottleError extends Error {
  constructor(status, retryAfterMs = 0) {
    super(`Throttled (HTTP ${status})`);
    this.name = 'ThrottleError';
    this.status = status;
    this.retryAfterMs = retryAfterMs;
  }
}

export function parseRetryAfterMs(headers, maxMs = 120_000) {
  const raw = headers?.['retry-after'];
  if (!raw) return 0;
  const sec = Number(raw);
  if (Number.isFinite(sec)) return Math.min(Math.max(sec * 1000, 1000), maxMs);
  const ts = Date.parse(raw);
  return Number.isFinite(ts) ? Math.min(Math.max(ts - Date.now(), 1000), maxMs) : 0;
}

// 绝不盲信 HTTP 200：既验魔数与最小体积，也揪出藏在 200 里的软限流页
export function verifyPdfPayload(body, minBytes = 1024) {
  if (body.length < minBytes || !body.subarray(0, 5).equals(Buffer.from('%PDF-'))) {
    const head = body.subarray(0, 4096).toString('utf8');
    if (SOFT_BLOCK_RE.test(head)) throw new ThrottleError(200);
    return false;
  }
  return true;
}

// 原子落盘：先写 .part 临时文件再 rename，断电也保证 0 残缺文件
export async function writeFileAtomic(target, buffer) {
  await fs.mkdir(path.dirname(target), { recursive: true });
  const tempPath = `${target}.part.${process.pid}.${Math.random().toString(16).slice(2, 8)}`;
  try {
    await fs.writeFile(tempPath, buffer);
    await fs.rename(tempPath, target);
  } catch (err) {
    await fs.rm(tempPath, { force: true }).catch(() => {});
    throw err;
  }
}

// 启动断点续传：以磁盘真实有效产物为唯一真相源
export async function looksLikeValidPdf(filePath, minBytes = 1024) {
  try {
    const stat = await fs.stat(filePath);
    if (stat.size < minBytes) return false;
    const fh = await fs.open(filePath, 'r');
    try {
      const head = Buffer.alloc(5);
      await fh.read(head, 0, 5, 0);
      return head.equals(Buffer.from('%PDF-'));
    } finally {
      await fh.close();
    }
  } catch {
    return false;
  }
}
```

### 模板 3：两级熔断冷却控制器 + 离线 `--self-check` 自检套件

```javascript
// cooldown_and_selfcheck.mjs
import assert from 'node:assert/strict';

export function createCooldownController({
  tabCooldownMs = 30_000,
  globalCooldownMs = 300_000,
  globalThreshold = 4,
  concurrency = 4,
} = {}) {
  const pausedWorkers = new Map();
  let faultStreak = 0;
  let globalBlockedUntil = 0;
  // 当并发数小于全局阈值时，自动切换为“连续异常次数（Fault Streak）”模式
  const streakMode = concurrency > 0 && concurrency < globalThreshold;

  function prune(now = Date.now()) {
    if (streakMode) return;
    for (const [id, until] of pausedWorkers.entries()) {
      if (until <= now) pausedWorkers.delete(id);
    }
  }

  function recordFault(workerId, { now = Date.now(), cooldownMs = tabCooldownMs } = {}) {
    const waitMs = cooldownMs > 0 ? cooldownMs : tabCooldownMs;
    if (streakMode) {
      faultStreak += 1;
      if (faultStreak >= globalThreshold) {
        globalBlockedUntil = Math.max(globalBlockedUntil, now + globalCooldownMs);
        return { scope: 'global', waitMs: globalBlockedUntil - now, count: faultStreak };
      }
      return { scope: 'worker', waitMs, count: faultStreak };
    }
    prune(now);
    pausedWorkers.set(workerId, now + waitMs);
    if (pausedWorkers.size >= globalThreshold) {
      globalBlockedUntil = Math.max(globalBlockedUntil, now + globalCooldownMs);
      return { scope: 'global', waitMs: globalBlockedUntil - now, count: pausedWorkers.size };
    }
    return { scope: 'worker', waitMs, count: pausedWorkers.size };
  }

  function markSuccess(workerId) {
    pausedWorkers.delete(workerId);
    if (streakMode) faultStreak = 0;
  }

  function getGlobalWaitMs(now = Date.now()) {
    if (globalBlockedUntil > 0 && now >= globalBlockedUntil) {
      globalBlockedUntil = 0;
      pausedWorkers.clear();
      faultStreak = 0;
    }
    return Math.max(0, globalBlockedUntil - now);
  }

  return { recordFault, markSuccess, getGlobalWaitMs };
}

// 离线自检示例：不启动浏览器、不发网络请求，1 秒验证核心状态机
if (process.argv.includes('--self-check')) {
  const t0 = 1_000_000;
  const ctrl = createCooldownController({ tabCooldownMs: 30_000, globalCooldownMs: 300_000, globalThreshold: 3, concurrency: 4 });
  assert.equal(ctrl.recordFault(1, { now: t0 }).scope, 'worker');
  assert.equal(ctrl.recordFault(2, { now: t0 + 1000 }).scope, 'worker');
  assert.equal(ctrl.recordFault(3, { now: t0 + 2000 }).scope, 'global');
  assert.equal(ctrl.getGlobalWaitMs(t0 + 2000), 300_000);
  assert.equal(ctrl.getGlobalWaitMs(t0 + 302_000), 0);
  console.log('Self-check passed!');
}
```

---

## 十、 2026 爬虫入门学习路线图与合规红线

如果你准备系统掌握现代数据采集，建议按这 4 个阶段循序渐进：

1. **阶段一（基础通信与防线认知）**：掌握 HTTP/HTTPS 报文、状态码、`Referer`、Cookie/Session 生命周期，理解以 AWS WAF + CloudFront 为代表的边缘风控信号含义。
2. **阶段二（现代浏览器自动化）**：掌握 Playwright 的 `launchPersistentContext`、`context.request`、`waitForResponse`、`waitForEvent('download')` 与 `iframe` 处理，跑通“快路径直连 + 懒加载兜底”。
3. **阶段三（稳健性与状态机）**：落地魔数校验、原子落盘、磁盘断点续传、单任务看门狗、四分类异常状态机与两级冷却控制器，并配套 `--self-check` 离线单元测试。
4. **阶段四（规模化与可观测）**：掌握任务分片、多通道隔离、优雅停机、实时指标监控与最终对账补漏闭环。

> **合规与工程边界（入门第一天就要刻在心里）**  
> 1. 优先使用官方 API 与开放数据集；  
> 2. 严格遵守 `robots.txt`、站点服务条款与授权范围，仅采集公开合规数据或本人/机构合法拥有访问权限的数据；  
> 3. 不对抗安全边界：不破解加密数据库、不编写绕过验证码（CAPTCHA）或人机验证的对抗脚本——遇到身份校验或验证挑战时，遵守“暂停 + 人工在可见浏览器中处理”的 HITL 原则；  
> 4. 克制速率、尊重源站：严格限制并发与请求频次、遵守 `Retry-After`，做对目标服务器友好的现代数据工程师。
