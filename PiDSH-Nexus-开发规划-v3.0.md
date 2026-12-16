# PiDSH Nexus 开发规划 v3.0

> 版本：3.0.1（整合 V2.0 长程任务、FDPP、三层文件架构、规范源、执行机制、收敛原则、权限与验证逻辑；已完成 13 轮原文逐条复核）  
> 日期：2026-12-14  
> 状态：可执行规划基线；尚未据此修改业务代码  
> 适用范围：`universal-workbench-4.0` / PiDSH Nexus 面向中小微企业的本地优先企业管理工作台  
> 来源：DeepSeek 分享对话 13 轮、当前仓库 `package.json` / `AGENTS.md` / `CURRENT-RELEASE.md` 的可读快照  
> 使用方式：本文件是只读主轴与全局地图；执行 agent 每次只能接收并执行一个任务规格。

---

## 0. 结论先行

本规划要解决的不是“再做一个更大的 Agent 平台”，而是把 PiDSH Nexus 做成一套 **本地优先、约束前置、执行受控、结果可验证、可持续迭代** 的企业管理 AI 协作工作台。

最终判断：

1. AI 的能力增长并未消除组织级稀缺性；真正稀缺的是验证、治理、权限与问责能力。
2. 企业级落地的瓶颈已经从“能否生成”迁移到“能否证明生成物可接受、可恢复、可追溯”。
3. 多 Agent 数量不是能力指标；无收敛条件的审查与协作会放大规则漂移、资源争用和公共资源崩溃。
4. PiDSH 必须保留领域模型、工作流、契约、数据台账、离线 HTML 与桌面壳等资产，但要把 dsh 从“架构核心”降级为可替换适配器。
5. 控制系统不能停留在网页工作台或流程图审批框中；必须落在只读规范、机器契约、运行时门控与 agent 权限边界之外的验证器中。
6. 交付不能按“周”假装推进；在 token 充足时，agent 可按批次连续执行，但必须用检查点、断点续传、预算门和收敛门控制节奏。
7. 规划不能是一次性文档；每个任务完成后都必须产生带证据的 Feedback Record，由规划控制器决定下一任务是继续、修复、扩展还是重构主轴。
8. 面向中小微企业的首层价值不是“功能最多”，而是“零依赖试用、低运维、审批可解释、故障可恢复、证据可核验”。
9. 面向生产环境，最终证据必须是机器可读 JSON、退出码、产物哈希、故障注入结果和可离线核验记录；Markdown 只能汇总，不能冒充验收事实。
10. 本项目明确不做类 SaaS 的集中式 Web 工作台。UI 只是运行时机制的可见表面，控制面必须在本地进程、声明式配置、代码契约和外部验证器中。

---

## 1. 项目性质与关键假设

### 1.1 仓库性质

- 当前项目是 Windows 10/11 x64 单机交付型应用与代理环境仓库，不是公共库，也不是已经完成的生产 SaaS。
- 目标是：方案目录复制到目标机后，可初始化、运行、产出、验证并继续迭代。
- 运行包必须离线可用；模型调用仅在用户明确配置后联网。
- 项目根目录是唯一工作区入口，不依赖开发机绝对路径、全局缓存或未声明用户目录。
- 现有 `app.html`、Tauri 桌面壳、13 域模型、工作流、审批、交付物、数据契约与台账是可复用资产。
- 当前本地快照未发现 `.git` 或根级 `LICENSE` 文件。任何“Apache-2.0 可商用”的结论必须在发布前以真实仓库许可证、第三方通知和分发物元数据再次核验。

### 1.2 关键假设

1. 当前主线仍是单机优先，再逐步扩展到小团队和内网部署。
2. 现有 dsh 运行时可以短期保留，但必须通过 `HarnessAdapter` 隔离，不得继续扩散直接依赖。
3. 所有业务域操作先以“读取、分析、建议”为低风险层；财务、HR、对外发送、删除、支付、写入业务系统属于高风险动作。
4. Agent Teams 仅作为受控执行劳动力，不拥有修改主轴规范、验证脚本和权限基线的权力。
5. 每次只执行一个任务流；全局地图只以只读背景提供。
6. 对任何第三方项目，先核验 LICENSE、版本、维护状态、供应链风险和实际 API，再决定“代码复用 / 契约对齐 / 设计借鉴 / 不使用”。

### 1.3 非目标

- 不做多租户 SaaS 后台。
- 不以浏览器工作台作为控制面。
- 不追求“几百个 agent”的演示效果。
- 不实现无人类问责的全自动企业运营。
- 不允许 agent 自行修改验收标准、放宽权限或删除失败测试。
- 不在 Batch 0 基础能力通过前提前实现 Batch 1–3。
- 不因某个开源项目存在就整体引入；优先抽取单个机制。
- 不擅自改动业务数据、模型凭据、用户目录和发布状态。

---

## 2. 不可变主轴

以下主轴编号用于任务规格、反馈记录和收敛门交叉引用。任务文件必须明确引用本次涉及的条款号。

### S1 状态持久化优先

任何会改变任务状态的操作，必须先写检查点，再执行下一步。检查点必须足以让一个新的 agent 实例在没有历史对话的情况下恢复。

- 违反判定：副作用时间早于检查点持久化时间。
- [check: `scripts/verify-checkpoint-ordering.ps1`]
- [review: 复盘时抽样对比检查点、日志和产物时序]

### S2 故障必须优雅挂起

网络中断、额度耗尽、模型服务不可用、审批待决、上下文需要压缩时，必须进入明确的 `PAUSED_*` 状态；不得在半写状态下硬崩溃。

- 损坏检查点必须回退到上一个完好检查点。
- 每个故障类型必须有故障注入测试。
- [check: `scripts/inject-faults.ps1`]

### S3 存储失败必须 fail-closed

当 `CheckpointStore.save()`、审计链写入或审批持久化失败时，立即停止所有会改变状态的操作，不得默认放行。

- [check: `scripts/inject-faults.ps1 --type storage-unavailable`]

### S4 单任务执行与范围冻结

执行 agent 只能执行本次下发的一个任务流。全局地图必须阅读但不得执行；不得提前设计后续批次接口，不得未经路由自行扩大范围。

- [check: `scripts/check-scope.ps1`]
- [review: 规划控制器检查 diff、产物清单和反馈 deviations]

### S5 验证不可由 agent 自证

“完成”不等于“可验收”。所有 DONE 必须对应外部验证器、脚本退出码、产物哈希、测试结果或人工审阅记录。agent 不得修改验证器、权限基线或验收标准。

- [check: 宿主机验证器 + `scripts/check-clause-coverage.ps1`]
- [review: 规划控制器抽样复跑一条 evidence 命令]

---

## 3. 总体架构决策

### 3.1 从“生成后审查”迁移到“生成前约束 + 运行中门控 + 生成后外部验证”

控制面顺序必须固定为：

1. **生成前**：领域模型、条款化规范、机器契约、权限 manifest、风险等级。
2. **生成中**：检查点、状态机、预算门、审批门、工具调用拦截、幂等键。
3. **生成后**：外部脚本验证、证据对照、哈希链审计、可回放记录、收敛门。

不允许把主要质量保障重新退化为“多找几个 agent 逐行 review”。生成者与审查者如果共享同一概率性推理模式，会产生相关性漏检；因此 AI 审查只能作为补充，必须有确定性检查、外部证据和人类问责。

同样，GitHub、中转服务或统一 API 网关解决的是连通性、调用便利和路由问题，不自动解决验证、权限和问责。

### 3.2 三层控制面 + 两个运行时目录

文件架构采用“3 个控制层 + 任务层 + 工作区”：

```text
universal-workbench-4.0/
├── spec/                              # 规范层：人类可读、只读、单一事实源
│   ├── spine/                         # 主轴，只有人工批准才能变
│   │   ├── 00-project-charter.md
│   │   ├── 01-spine-constraints.md
│   │   ├── 02-batch-map.md
│   │   ├── 03-production-readiness.md
│   │   └── spine-changelog.md
│   ├── protocol/                      # FDPP、收敛、权限、边界
│   │   ├── 10-feedback-protocol.md
│   │   ├── 11-routing-rules.md
│   │   ├── 12-fail-closed.md
│   │   ├── 13-convergence-gate.md
│   │   └── 14-boundaries.md
│   └── acceptance/                    # 批次验收清单，逐项引用脚本
│       ├── batch0-acceptance.md
│       ├── batch1-acceptance.md
│       ├── batch2-acceptance.md
│       └── batch3-acceptance.md
├── contracts/                         # 契约层：机器可强制，agent 不得修改
│   ├── checkpoint.schema.json
│   ├── feedback.schema.json
│   ├── harness-adapter.d.ts
│   ├── runtime-errors.ts
│   ├── cloakpipe.manifest.yaml
│   └── cairn-policy.yaml
├── scripts/                           # 执行层：由宿主机/外部 CI 运行
│   ├── verify-app-standalone.ps1
│   ├── verify-run.ps1
│   ├── inject-faults.ps1
│   ├── check-convergence.ps1
│   ├── check-clause-coverage.ps1
│   └── verify-script-baseline.ps1
├── tasks/                             # 任务层：每次只下发一个
│   ├── batch0-01-checkpoint-store.md
│   ├── batch0-02-failure-detector.md
│   ├── batch0-03-budget-manager.md
│   ├── batch0-04-handoff.md
│   └── ...
└── work/                              # 运行时数据：agent 唯一默认可写区
    ├── checkpoints/
    ├── handoffs/
    ├── feedback/
    ├── artifacts/
    ├── task-journal/
    └── verification-queue/
```

`spec/`、`contracts/`、`scripts/` 是三层控制面；`tasks/` 是本次执行入口；`work/` 是可写的运行数据区。

### 3.3 规范源规则

- `.md` 写“为什么、约束、流程、什么算通过”；接口、schema、权限、枚举和可执行逻辑以代码/契约文件为准。
- 每条规范必须有唯一编号，例如 `S1`、`PRD-04`、`FB-03`。
- 每条可检查条款必须标注 `[check: scripts/xxx.ps1]`；无法脚本化时标注 `[review: 人工]` 并明确审什么。
- 每个任务规格必须引用本次覆盖的条款号。
- Feedback 的 evidence 必须覆盖任务规格引用的每一个条款号，否则反馈打回。
- 每次从检查点恢复时，`HandoffReader` 必须从 `spec/` 重新读取 `activeConstraints` 对应原文并输出重注入确认，不能只依赖旧对话历史。
- 若 `.md` 与 schema/代码冲突，以 schema/代码为执行事实，同时创建规范修订任务；不得让冲突长期存在。
- 单个规范文件建议不超过 200 行；每次只给 agent 本次需要的裁剪切片，避免上下文膨胀。

### 3.4 收敛原则

#### Anthropic 四条收敛规则的工程化版本

| # | 中文规则 | 分享页给出的 English structured equivalent |
|---|---|---|
| 1 | 同一方案经过三轮审查仍未收敛，必须提示作者退一步重新考虑方案，而不是继续在同一方案上打补丁。 | After three rounds, the reviewer prompts the author to step back and reconsider the approach, rather than continue patching within the same approach. |
| 2 | 前几轮之后只审新增改动，把审查范围收窄到“这一轮改了什么”。 | After the first few rounds, review only the incremental changes, narrowing the scope to “what changed in this round.” |
| 3 | 标出缺陷类别，让作者一次修完同类问题，而不是修一行、触发一轮、再修一行。 | Flag the class of defect so the author can fix all instances of the same class in one pass, instead of fixing one line, triggering a round, and fixing another line. |
| 4 | 已经提过的问题不再重复；重复发现作为噪声抑制。 | Do not repeat issues that have already been raised; repeated findings are noise and are suppressed to zero. |

来源边界：分享页明确说明，原英文工程博客的逐字全文未能直接抓取，因此上述英文是“结构化对应表述”，不是可引用的逐字原文。规划和实现可以复用规则语义，但若对外发布，必须重新定位并引用 Anthropic 原始文章。

#### 本项目新增的收敛门

- 每批次维护 `verificationQueue`；默认上限 20。达到阈值后暂停生成，优先清空验证队列。
- 所有 DONE 必须来自无未验证产物的状态。
- FIX 不得跨任务流；跨任务流必须升级为 EXTEND。
- 无法收敛的 RESHAPE 必须暂停，由人工规划控制器批准，不得由执行 agent 自行改主轴。
- 已通过的收敛条件只能增加，不能因进度压力删除。
---

## 4. V2.0 执行模型：连续执行、检查点与断点续传

### 4.1 基本单位

- **Batch**：一组可原子验证的任务集合。批次内可按依赖并行，但默认一次只下发一个任务流。
- **Atomic Step**：不可在半途安全暂停的最小工作单元。当前步骤完成后，才允许写入 `PAUSED_*` 并退出。
- **Checkpoint**：批次、任务和审批前后的持久化状态快照。
- **Resume**：新 agent 实例启动后先读取最新检查点、handoff 和 `activeConstraints`，从正确步骤继续。
- **Convergence Gate**：验证队列、反馈条款覆盖、风险登记和批次验收全部通过后，才允许进入下一批次。

### 4.2 状态枚举

检查点状态固定为：

- `RUNNING`
- `PAUSED_NETWORK`
- `PAUSED_BUDGET`
- `PAUSED_APPROVAL`
- `FAILED`
- `DONE`

说明：

- `PAUSED_NETWORK`：模型 API、网络或外部服务不可用。
- `PAUSED_BUDGET`：token/费用预算达到硬上限或上游额度耗尽。
- `PAUSED_APPROVAL`：审批待决或审批人不可用；不得自动放行。
- `FAILED`：存储不可用、检查点损坏、不可恢复的一致性错误或人工终止。
- `DONE`：任务验收通过且验证队列无待验证项。

### 4.3 检查点最小字段

```json
{
  "taskId": "batch0-01",
  "batchId": "B0",
  "stepId": "0.1.3",
  "status": "RUNNING",
  "completedSteps": [],
  "pendingSteps": [],
  "artifactHashes": {},
  "pendingApprovals": [],
  "tokenConsumed": 0,
  "externalServiceState": {},
  "contextSnapshot": {},
  "activeConstraints": ["S1", "S2", "S3"],
  "previousCheckpointHash": "sha256:...",
  "schemaVersion": 1,
  "createdAt": "2026-12-14T00:00:00Z"
}
```

### 4.4 连续执行节奏

- token 充足时可连续执行多个已完成依赖的批次。
- 所有 20 个步骤、关键审批前后、任务完成和故障发生时必须更新检查点与 handoff。
- 生成与验证不能无限脱节：验证队列达到上限即暂停生成。
- 每批次唯一强制停顿点为：故障挂起、审批待决、收敛门未通过。
- 不允许用“时间到了”判定完成，只允许用证据判定完成。

### 4.5 原文明确给出的默认参数

- 网络健康检查连续失败默认 `N=3` 次。
- 审批人不可用默认等待 `24h`，保持 `PAUSED_APPROVAL`，不得自动放行。
- `PAUSED_BUDGET` 的额度恢复探测默认每 `5min` 一次，自动续传默认关闭。
- 批次预算默认按任务流估算 × `1.5` 安全系数。
- 连续执行默认每 `20` 步触发一次 `ContextCompactor` 与 `HandoffWriter`。
- 验证队列默认上限 `20` 个待验证项。
- 规划增量使关键路径延长超过 `20%` 时，触发规划控制器评审。
- 上下文压缩验收要求压缩后小于原上下文 `30%`，且在连续 50 步测试中不丢关键决策与产物哈希。

---

## 5. 批次规划

### 5.1 依赖图

```text
Preflight P0（仓库与许可证基线）
  └── Batch 0
      ├── 0.1 CheckpointStore
      ├── 0.2 FailureDetector / ResumeManager
      ├── 0.3 BudgetManager
      └── 0.4 Handoff / ContextCompactor
          └── Batch 0 收敛门 + 端到端故障演练
              └── Batch 1
                  ├── 1.1 app.html 确定性构建与离线验证
                  ├── 1.2 verify:standalone 脱离 dsh
                  └── 1.3 L1 治理盘点
                      └── Batch 1 收敛门
                          └── Batch 2
                              ├── 2.1 HarnessAdapter / OmaAdapter / DshAdapter
                              ├── 2.2 ApprovalBridge
                              ├── 2.3 verifyRun / run-record
                              └── 2.4 契约证据验证 + L2 治理盘点
                                  └── Batch 2 收敛门
                                      └── Batch 3（按触发条件）
                                          ├── 3.1 cairn 审计与预算
                                          ├── 3.2 CloakPipe 工具边界
                                          ├── 3.3 BailingHub 存量系统对接
                                          ├── 3.4 组织级治理参考
                                          └── 3.5 最终治理盘点与交付包
```

### 5.2 Preflight P0：仓库与许可证基线

目的：纠正分享对话中的仓库假设，确认后续任务不是建立在过期信息上。

任务：

1. 确认真实 Git 根目录、当前分支、commit、工作树状态；当前本地快照不是 Git 根目录，必须先确认正式开发 checkout。
2. 记录 `package.json`、`package-lock.json`、`app.html`、`CURRENT-RELEASE.md`、核心脚本和当前安装包的 SHA-256。
3. 确认根级 LICENSE、`THIRD_PARTY_NOTICES.md` 与目标分发形态是否一致；若许可证证据不足，禁止宣称“许可证干净”。
4. 运行当前最小基线：`npm run build:app`、`npm run design:verify`、`npm run verify:workflow-contracts`、`npm run verify:workflow-delivery`、`npm run 4.0:verify`。
5. 记录当前 dsh 版本与所有直接依赖点：分享页提到 `0.1.7-rc.2`，本地 `CURRENT-RELEASE.md` 显示 `0.2.0-rc.2`；以 P0 实际安装/包元数据为准，并形成后续 `DshAdapter` 迁移清单。
6. 确认没有真实 API Key、Token、Cookie、业务数据或用户目录内容进入规划、报告或测试证据。

验收：

- `P0-baseline.json` 存在，包含命令、退出码、版本、哈希、时间戳。
- 失败项被明确记录，不得用 Markdown 摘要覆盖 JSON 事实。
- 许可证结论有具体文件路径或明确标记“待核验”。

收敛门：P0 证据可复现后，才允许开始 0.1。

---

## 6. Batch 0：故障恢复与状态管理基础设施

Batch 0 不产出业务功能，但决定后续代码能否在连续执行、网络中断和 token 耗尽时保持可恢复。Batch 0 未通过，不得进入 Batch 1。

### 6.1 任务流 0.1：CheckpointStore 与状态快照协议

Owner：Runtime Infrastructure Agent。

实现：

- `save(checkpoint)`、`loadLatest(taskId)`、`listCheckpoints(taskId)`、`prune(olderThan)`。
- 默认 SQLite WAL 模式；备选文件系统写入，但必须使用临时文件、flush/fsync、原子 rename。
- 维护检查点哈希链：每个检查点包含前一个检查点哈希。
- 加载时校验 schema、版本和哈希链；损坏时拒绝加载并回退到上一个完好快照。
- 旧 schema 只允许兼容读取；新增字段应为可选，并记录 `schemaDrift`。

输出：

- `src/checkpoint/CheckpointStore.ts`
- `contracts/checkpoint.schema.json`
- 单元测试与故障注入测试
- 检查点写入时序证据

验收：

- `save()` 中途 kill 后，只能恢复上一个完好检查点。
- 篡改任意一字节后，哈希链校验拒绝该检查点。
- 连续写入 1000 个检查点后，`loadLatest()` 在 200ms 内返回；若环境无法达到，必须记录实际基线与原因。
- 100% 通过后才可执行 0.2。

### 6.2 任务流 0.2：FailureDetector 与优雅挂起

Owner：Runtime Infrastructure Agent。

故障检测：

- 网络中断：健康检查连续失败 N 次或请求超时。
- token 额度耗尽：HTTP 429、`insufficient_quota` 或本地预算达到上限。
- 模型服务不可用：连续 5xx 或延迟超阈值；若配置 fallback，则先切换并记录。
- 存储不可用：`save()` 抛错，直接 `FAILED`，停止所有状态变更。
- 审批人不可用：超时保持 `PAUSED_APPROVAL`，绝不自动放行。
- 上下文漂移：达到步骤阈值或压缩触发条件，完成当前原子步骤后写入 handoff。

恢复：

- `ResumeManager` 依据状态决定重试、等待、重新通知或进入人工队列。
- `PAUSED_BUDGET` 恢复探测默认关闭自动续传，必须显式开启或人工确认。
- 幂等键必须覆盖同一 `runId + stepId + actionId`，防止恢复后重复副作用。

验收：

- 网络、额度、进程 kill、存储不可用每个类型至少一个故障注入测试。
- 中断前后最终产物哈希一致。
- 恢复后不重复已完成步骤和副作用。
- 存储不可用时没有任何新增业务副作用。

### 6.3 任务流 0.3：BudgetManager

Owner：Runtime Infrastructure Agent + Governance Agent。

实现：

- 批次预算、任务流预算、agent 预算三层归因。
- 80% 写入预警检查点；100% 触发 `PAUSED_BUDGET`。
- 本地预算拦截必须在请求发出前完成，不得依赖上游扣费后再发现。
- 与 cairn `BudgetExceeded` 语义对齐；启用 cairn 时由其硬门控，L1/L2 可用本地实现。
- 记录 `taskId`、`batchId`、`agentId`、模型、token、费用与时间窗口。

验收：

- 预算 80% 和 100% 行为可重复。
- 额度耗尽时不硬崩溃、不丢状态、不重复扣费。
- 归因总和与批次总消耗误差小于 1%。
- 第三次预算或恢复测试仍失败则 HALT，等待人工介入。

### 6.4 任务流 0.4：Handoff 与 ContextCompactor

Owner：Runtime Infrastructure Agent。

实现：

- `ContextSnapshot`：当前目标、已完成步骤摘要、待处理输入、未决审批、关键决策、产物哈希、下一步。
- `HandoffWriter` 生成 `handoff-<taskId>.md` 与结构化 handoff JSON。
- `HandoffReader` 读取检查点与 handoff，重注入 `activeConstraints`，输出理解自检。
- 每 20 步或关键节点执行一次 `ContextCompactor`；压缩后必须比对关键状态。
- handoff 本身写入检查点哈希，形成可审计交接链。

验收：

- 销毁原 agent 内存与对话历史后，新实例仅凭检查点和 handoff 成功续跑。
- 压缩后上下文小于原上下文 30%，关键决策、未决项和产物哈希不丢失。
- handoff 中的 `nextStep` 与检查点 `pendingSteps[0]` 自动一致。
- handoff 链任何一个环节哈希不一致时收敛门拒绝通过。

### 6.5 Batch 0 收敛门

必须同时满足：

- 0.1–0.4 全部验收通过。
- 四类故障按顺序注入的一端到端演练通过。
- 无重复副作用，恢复后产物哈希与无故障运行一致。
- 验证队列待处理为 0。
- 所有引用的条款都有 evidence 覆盖。
- 生成 `Batch0-resilience-drill.json` 和人类可读摘要。

未通过时，agent 只能继续提交 FIX/EXTEND，不得开始 Batch 1。
---

## 7. Batch 1：L1 零依赖交付物加固

目标：把 `app.html` 变成真正可独立分发、确定性构建、脱机可验证的第一级交付物；现有门禁在不安装 dsh profile 时仍可执行。

### 7.1 任务流 1.1：app.html 离线可复现性

Owner：Build & Release Agent。

任务：

1. 在干净克隆中执行 `npm ci` 和 `npm run build:app`，记录 Node/npm/PowerShell/OS/时间戳。
2. 计算产物 SHA-256，并写入检查点。
3. 将 `app.html` 单独复制到无 Node、无仓库、无 dsh 的环境，验证 13 域驾驶舱、数据内联、导航、只读台账和离线双击运行。
4. 对 `app.html` 做领域模型完整性检查；字段、枚举、表头必须与 `npm run design:verify` 当前 21 项检查一致。
5. 生成 Windows `verify-app-standalone.ps1`，也可提供 `.sh` 等价实现；脚本必须能在不含开发环境变量的目录中执行。
6. 两次独立干净构建必须得到相同哈希；不一致时挂起为 FAILED，并记录时间戳、随机数、依赖浮动、文件顺序等非确定性来源。

输出：

- `app.html`
- `app.sha256.json`
- `L1-verification-report.json`
- `scripts/verify-app-standalone.ps1`

验收：

- 无 Node 环境可打开并验证核心旅程。
- `verify-app-standalone.ps1` 退出码为 0。
- 13 域字段数量与 `design:verify` 输出逐项匹配。
- 构建中途 kill 后可利用缓存继续；最终产物哈希与不中断构建一致。
- 若确定性要求无法满足，必须进入 FAILED/EXTEND，不得用“可接受差异”自行放行。

### 7.2 任务流 1.2：门禁脱离 dsh

Owner：Build & Release Agent。

任务：

1. 审计现有门禁：`verify:deliveries`、`verify:workflow-contracts`、`verify:workflow-delivery`、`verify:delivery-ui`、`verify:app`、`verify:platform`、`verify:shell` 等。
2. 标记所有对 dsh 插件 API、profile、宿主 UI 或内部数据结构的依赖。
3. 用纯静态、Playwright/Puppeteer 或无头浏览器断言替代不必要耦合。
4. 合并为 `npm run verify:standalone`，输出结构化 JSON：`passed`、`failed`、`skipped`、`reason`、`evidencePath`。
5. 每个检查项独立可重跑；恢复时只重跑失败项及其依赖项。
6. 在未安装 dsh、未配置 runtime profile 的干净环境中执行。
7. 验证脚本由宿主机/外部 CI 执行，agent 不能修改脚本或报告生成逻辑。

验收：

- `npm ci && npm run verify:standalone` 在干净环境中退出码 0。
- 不允许出现“等待 dsh 环境”的 skipped。
- 在第 10 个检查项中途 kill 后，可从失败项继续，最终报告与不中断执行一致。
- 结构化 JSON 是事实源，Markdown 只汇总。

### 7.3 任务流 1.3：L1 治理基线盘点

Owner：Governance Agent。

使用 ACR 六层作为检查框架：

- Identity & Purpose Binding
- Behavioral Policy Enforcement
- Autonomy Drift Detection
- Execution Observability
- Self-Healing & Containment
- Human Authority

每层标记“已覆盖 / 部分覆盖 / 空白”，且：

- “已覆盖”必须引用具体代码、契约或脚本。
- “空白”必须进入 Batch 2 任务池。
- 盘点结果写入检查点，网络中断后可继续。

Batch 1 收敛门：

- 1.1–1.3 全部通过。
- 双次构建哈希一致。
- 无 Node 环境验证通过。
- `verify:standalone` 在无 dsh 环境全绿。
- L1 治理矩阵有证据引用。
- 验证队列为空。

---

## 8. Batch 2：L2 运行时替换与持久化治理

目标：把 dsh 从核心运行时降级为适配器；用本地运行时、持久化审批、可核验运行记录和契约证据建立 L2 控制面。

### 8.1 任务流 2.1：HarnessAdapter 与双适配器

Owner：Runtime Agent。

最小接口：

```ts
interface HarnessAdapter {
  runAgent(agentConfig, input, options): Promise<AgentResult>;
  requestApproval(request: ApprovalRequest): Promise<ApprovalDecision>;
  getRunRecord(runId: string): Promise<RunRecord>;
  capabilities(): AdapterCapabilities;
}
```

要求：

- 审批请求绑定被审内容的 SHA-256 和幂等键。
- 显式故障语义：`NetworkError`、`QuotaError`、`ServiceUnavailableError`、`StorageError`。
- 同一 `runId + stepId + idempotencyKey` 重复调用不得产生重复副作用。
- `DshAdapter` 保留现有能力作为回退；不得继续在业务层直接 import dsh。
- `OmaAdapter` 对接 OMA 的 `runAgent()` / `runTasks()` / `runTeam()`、持久化审批和 `verifyRun()`。
- 接口签名、错误语义和幂等规则一经冻结写入 `contracts/harness-adapter.d.ts`，后续变更走 RESHAPE。

验收：

- `src/` 中的 dsh 直接引用仅出现在 `DshAdapter`。
- 同一工作流分别走 dsh/OMA，在语义层输出结构一致、审批门位置一致。
- 网络中断注入时抛 `NetworkError`，不得静默返回空结果。
- 恢复测试确认副作用只发生一次。

### 8.2 任务流 2.2：ApprovalBridge 与 OMA durable approval

Owner：Runtime Agent + Governance Agent。

任务：

- 将每个审批节点映射为 `ApprovalRequest`：
  `{ runId, stepId, proposalContent, contentHash, idempotencyKey }`。
- `proposalContent` 必须是审批人实际看到的内容；`contentHash = sha256(proposalContent)`。
- 先持久化审批请求，再发送通知；通知失败不影响 pending 状态。
- 审批决策使用原子 first-wins，支持 approve/reject/edit。
- 审批超时默认保持 `PAUSED_APPROVAL`，升级给备用审批人或告警通道，不得自动批准。
- PiDSH 审批 UI 与 OMA 存储通过 `ApprovalBridge` 双向同步。

验收：

- 审批前 kill、决策后 kill、存储不可用三类测试通过。
- 篡改审批 JSON 后 fail-closed。
- 绕过 `ApprovalBridge` 直接调用副作用工具时，集成测试必须失败。
- 同一审批不可被重复决策。

### 8.3 任务流 2.3：verifyRun 与可离线核验记录

Owner：Runtime Agent。

任务：

- 所有 OMA 工作流默认开启 run journal。
- 每次交付物生成 `run-record.json` 和 `verify-run.ps1`。
- 宿主机可离线执行验证，输出 `VERIFIED`、`INCONCLUSIVE`、`INCOMPLETE` 或 `FAILED`。
- 运行未完成时生成 `run-record.partial.json`，不得生成看似完整的正式记录。
- 能力边界写清楚：`verifyRun()` 检查记录内容与来源事件的一致性，不证明 journal 从未被编辑，不能宣传为完整防篡改审计。

验收：

- 正常完成运行输出 `VERIFIED`。
- 被驱逐窗口输出 `INCONCLUSIVE`，不得误报成功或失败。
- 80% 中断输出 `INCOMPLETE`。
- 人为篡改事件后不能输出 `VERIFIED`。

### 8.4 任务流 2.4：契约证据验证与 L2 治理盘点

Owner：Runtime Agent + Governance Agent。

任务：

- 借鉴 Flyto2 `WorkflowSpec → ValidationReport → ExecutablePlan` 与 evidence-backed verification。
- 每个“已完成”声明必须有对应契约证据；无证据标记 `UNVERIFIED`。
- 将 Agent 声称完成的事项与其 action contract、实际产物、命令退出码和哈希对照。
- 完成第二轮 ACR 六层盘点，重点检查：
  - P2 行为策略是否真的在执行前拦截；
  - P4 是否记录谁审批、看到了什么、调用了什么；
  - P6 审批是否按 plan/task/tool-call 风险分级。

Batch 2 收敛门：

- 2.1–2.4 全部通过。
- dsh 仅存在于适配器。
- 审批不可绕过，持久化和恢复测试通过。
- `verify-run` 能力边界已声明。
- 契约声明与证据一致。
- L2 治理盘点完成；P2 或 P6 若仍空白，强制触发 Batch 3。

---

## 9. Batch 3：L3 治理 Sidecar 与组织级能力

触发条件：

- 客户需要多用户、多角色、成本归因或内网部署；或
- Batch 2 盘点中 P2/P6 未达到“部分覆盖”；或
- 需要受治理地接入存量 ERP/CRM/财务系统。

若 L2 已能满足单一企业主场景，可整体跳过，但必须在交付文档中写明“未触发、原因、残余风险”。

### 9.1 任务流 3.1：cairn 审计与硬预算

- cairn 作为独立进程/内网 sidecar。
- 高风险动作进入 `CairnSidecarAdapter` 和策略门。
- append-only 哈希链审计：每行绑定前一行哈希。
- `cairn verify` 可逐事件校验与回放。
- sidecar 不可用时高风险动作 fail-closed；低风险动作是否降级必须在配置中显式声明。
- 验收：高风险动作必须等待审批；删改审计行后链校验失败；恢复后可重新提交 pending 动作。

### 9.2 任务流 3.2：CloakPipe 工具调用边界

- 为每个副作用工具建立 `cloakpipe.manifest.yaml`。
- 未声明工具、未声明参数默认拒绝。
- 金额、频次、对象范围等条件审批在工具调用前执行。
- 审批必须绑定精确调用和签名回执。
- 拒绝信息不得回显敏感参数。
- 验收：未声明工具被拒绝；金额 150 的退款触发审批；50 按规则直接通过；删除/发送/写入测试均覆盖。

### 9.3 任务流 3.3：BailingHub 与存量系统对接

- 从现有 OpenAPI 派生 Agent Capability Contract（ACC）。
- 用 `x-agent-capability` 等元数据声明能力、身份、范围、风险和审批要求。
- Agent 不直接访问业务系统，只经过受治理契约端点。
- 每次调用进入审计轨迹，敏感操作 HITL，重复调用幂等拦截。
- 适用对象：中小微企业已有 ERP/CRM/财务系统的低侵入接入。
- 验收：未授权字段不可调用；越权 scope 被拒绝；重复调用不产生重复业务副作用；审计可回溯。

### 9.4 任务流 3.4：组织级治理参考层

不作为强制依赖，只在多用户/多角色场景下抽取数据模型：

- Paperclip：org chart、目标对齐、按 agent/项目/公司的预算，80% 预警、100% 暂停。
- Agent Barn：按 agent 的访问角色、模型 key、成本归因、对话/工具/系统事件轨迹。
- igni-core：allow / ask / deny 规则、组织级 managed settings 作为不可逾越地板、headless 模式。
- ACR：六层运行时控制作为持续验收清单。

验收：

- 角色权限矩阵可机器读取。
- deny 规则永远优先于 allow/ask。
- 每 agent 成本可归因。
- 组织级 managed settings 不能被用户或 agent 自我放宽。

### 9.5 任务流 3.5：最终治理盘点与中小微企业交付包

输出：

- `app.html`：L1 零依赖交付。
- Tauri 桌面壳安装包：L2，本地运行时。
- OMA 运行记录与 `verify-run.ps1`。
- 可选 cairn 配置、CloakPipe manifest、BailingHub ACC 示例。
- `GOVERNANCE-README.md`：以非技术语言说明系统能做什么、不能做什么、在哪里等待审批、出问题查哪份记录。
- `ACR-final-matrix.json`：六层治理覆盖证据。
- SBOM、第三方通知、许可证清单、脚本哈希基线。

Batch 3 收敛门：

- 所有目标场景 PRD 项通过。
- 高风险动作不可绕过审批。
- 审计链、工具边界、数据边界、权限最小化均有证据。
- 全新 Windows 笔记本上可在不安装 Node、不配置 dsh、不连接云服务的情况下打开并验证 L1。
- `GOVERNANCE-README.md` 中每句“能做什么”都有测试或脚本引用，每句“不能做什么”都有明确边界。
---

## 10. FDPP：Feedback-Driven Planning Protocol

FDPP 使规划从静态清单变成反馈驱动的运行时。主轴冻结，枝叶随反馈生长；每个任务完成都必须反馈、复盘，再决定下一任务。

### 10.1 主轴与枝叶

主轴（必须人工批准）：

- Batch 0 → 3 的划分与依赖。
- 检查点必填字段、`HarnessAdapter` 接口签名、审批 fail-closed 语义。
- 每批次收敛门与 Production Readiness Definition。
- 权限边界与验证器隔离原则。

枝叶（可由反馈产生，但仍需证据与路由）：

- 子任务、测试用例、故障注入场景。
- 兼容性处理、文档补充和边界条件。
- 由 FIX/EXTEND 产生的新任务。
- 不削弱主轴判据的验收细化。

主轴变更必须走 `SPINE-CHANGE`：

- 写入 `spec/spine/spine-changelog.md`。
- 说明变更原因、影响批次、已完成产物、迁移方案和最坏后果。
- 由人工规划控制器批准。
- 未批准的主轴变更在收敛门视为违规。

### 10.2 Feedback Record

每个任务结束时必须写 `work/feedback/feedback-<batch>-<task>.json`：

```json
{
  "feedbackId": "FB-B0-0.1-001",
  "batchId": "B0",
  "taskId": "0.1",
  "timestamp": "2026-12-14T00:00:00Z",
  "outcome": "DONE",
  "evidence": {
    "commands": [],
    "exitCodes": [],
    "artifactHashes": {},
    "logs": [],
    "testResults": {
      "passed": 0,
      "failed": 0,
      "skipped": 0
    },
    "skippedReasons": []
  },
  "deviations": [],
  "verificationQueueStatus": {
    "pending": 0,
    "verified": 0,
    "rejected": 0
  },
  "tokenConsumed": 0,
  "handoffPath": "",
  "resolutionRefs": []
}
```

反馈质量门：

- `commands` 和 `exitCodes` 一一对应，第三方可重跑。
- 产物必须有 SHA-256。
- 每条 deviation 必须有 `evidenceRef`。
- skipped 必须有原因，不得写“等待环境”。
- outcome=DONE 但验证队列未清空时，视为未收敛。
- 无 evidence 的“已完成”不接受。

### 10.3 反馈路由

| 类型 | 触发条件 | 规划动作 | 批准者 | 是否阻塞 |
|---|---|---|---|---|
| FIX | 当前任务内部缺陷 | 追加 `<task>-FIX-<n>` 并重跑验收 | Owner | 是，直到全绿 |
| EXTEND | 发现原规划遗漏的必要工作 | 当前批次新增 `<batch>.<next>` 任务流，更新依赖图 | Owner + Governance Agent | 是 |
| RESHAPE | 主轴假设错误、冻结接口不可行 | 发起 SPINE-CHANGE，受影响任务暂停 | 人工规划控制器 | 是 |
| RISK | 潜在生产风险，不影响当前执行 | 登记 `risk-register.md`，分配 owner 和触发条件 | Governance Agent | 否 |
| LEARN | 可复用经验或上下文补充 | 写入 handoff、lessons-learned | Owner | 否 |

强制规则：

- FIX 不得跨任务流；跨任务流必须升级 EXTEND。
- EXTEND 必须同步检查收敛门是否需要增加条件。
- RESHAPE 必须包含“不改主轴的最坏后果”。
- 禁止把应修的 FIX 降级成 LEARN。
- 风险一旦影响当前验收，必须升级 FIX/EXTEND。

### 10.4 增量合并

编号规则：

- 当前任务内修复：`<task>-FIX-<序号>`。
- 批次内新增任务流：`1.4`、`1.5` 等，不插入已冻结编号之间。
- 主轴过渡批次：`Batch 2.5` 等小数编号，必须人工批准。

合并要求：

- 更新 `batch-graph.json` 的 `dependsOn` 和 `blocks`。
- 重算关键路径；若延长超过 20%，触发规划控制器评审。
- 收敛门只增不减。
- 新 schema 字段必须可选，旧检查点可平滑加载。
- 新增任务不得让已完成检查点失效。

### 10.5 规划控制器

角色：人工 + Governance Agent 组合。

职责：

- 审核反馈证据质量。
- 执行 FIX/EXTEND/RESHAPE/RISK/LEARN 路由。
- 防止将 FIX 错误降级为 LEARN。
- 批准主轴变更。
- 维护依赖图、风险登记和收敛门。
- 有权拒绝关闭批次，并列明未满足项。

限制：

- 不代替 Owner 执行代码任务。
- 不无书面理由拒绝 RESHAPE。
- 不移除已经通过的收敛条件。
- 不以“进度优先”放宽生产门禁。

---

## 11. 单任务下发模型

### 11.1 不能一次全发，也不能只发孤立任务

- 一次全发：agent 会跳批次、预设计接口、堆积未验证产物。
- 只发孤立任务：agent 没有全局约束，会造成接口漂移和返工。
- 正确方式：**全局地图只读提供；每次只执行一个原子任务；完成后反馈、复盘、再下发下一任务。**

### 11.2 三件套

每次下发只包含：

1. **只读背景 Spine Read-Only Brief**：项目位置、当前批次、主轴约束、后续批次存在但禁止执行。
2. **运行协议 FDPP 精简版**：Feedback 格式、证据要求、FIX/EXTEND/RESHAPE 边界、验证队列规则。
3. **本次任务 Single Task Spec**：一个任务流，明确 Owner、输入、输出、冻结接口、验收脚本和故障注入。

只有第三件是“本次执行范围”，前两件是只读约束。

下发时必须附一份裁剪后的“必读清单”，并要求 agent 在执行前输出确认，例如：

```text
已读清单确认：S1-S5 已理解，本次任务为 batch0-01；
冻结接口为 CheckpointStore / Checkpoint schema；
写权限限于 work/checkpoints/；不执行 Batch 1 任何任务。
```

如果确认中的接口、任务编号或写权限与实际不符，规划控制器直接打回重读，不进入执行。

### 11.3 Batch 0 下发顺序

默认串行：

1. `0.1 CheckpointStore` → Feedback → 复盘。
2. `0.2 FailureDetector` → Feedback → 复盘。
3. `0.3 BudgetManager` → Feedback → 复盘。
4. `0.4 Handoff` → Feedback → 复盘。
5. Batch 0 端到端故障演练 → 收敛门。

0.2 与 0.3 在 0.1 冻结接口后技术上可并行，但只有在规划控制器明确批准、且两者写入范围不重叠时才允许。默认遵循“一次一任务”。

### 11.4 可直接复制的单次下发模板

```text
【本次任务：Batch <X> · 任务流 <X.Y> <名称>】

一、只读背景（必须遵守，不得执行）
- 项目主轴：Batch 0–3，当前处于 Batch <X>，本次只执行 <X.Y>。
- 主轴约束：
  1. 状态变更先写检查点，再执行下一步。
  2. 故障必须优雅挂起为 PAUSED_*，不得硬崩溃。
  3. 存储失败 fail-closed。
  4. 禁止实现本次范围外功能，禁止预设计后续批次接口。
  5. 本任务冻结的接口：<列出>。后续修改须走 EXTEND/RESHAPE。
- 已完成依赖：<检查点、handoff、已冻结接口和产物哈希>。

二、运行协议
- 结束时提交 feedback-<batch>-<task>.json，必须含 evidence。
- 无证据的 DONE 不被接受。
- FIX 在本任务内追加 <task>-FIX-<n> 并重跑验收。
- EXTEND/RESHAPE 写入 deviations，暂停等待复盘。
- 验证队列未清空时不得标记 DONE。

三、任务规格
- Owner：<角色>
- 输入：<文件/接口/检查点>
- 任务：<步骤 1..n>
- 输出：<产物、路径、格式>
- 验收条件（至少一个故障注入）：
  1. <命令 + 期望 exit code>
  2. <故障场景 + 期望状态>
  3. <条款覆盖 + 接口冻结声明>

四、边界
- 不得启动 Batch <X+1>。
- 不得修改冻结接口。
- 不得修改 spec/、contracts/、scripts/ 或验收标准。
- 不得在验收未通过时标记 DONE。
```

### 11.5 每轮复盘动作

规划控制器必须：

1. 抽一条 evidence 命令自行复跑。
2. 检查 deviations 是否存在被错误降级的 FIX。
3. 检查验证队列是否清空。
4. 检查主轴和冻结接口是否被改动。
5. 决定：继续原计划、追加 FIX、增加 EXTEND、发起 RESHAPE 或暂停。
6. 只有决定完成后，才生成下一份任务规格。

---

## 12. 权限模型与防篡改边界

### 12.1 角色权限

| 角色 | 可写 | 只读 | 禁止 |
|---|---|---|---|
| 人类规划控制器 | 主轴变更记录、批准记录 | 全部 | 代替执行 agent 伪造证据 |
| Governance Agent | 风险/路由/治理报告 | 全部 | 伪造测试、删除收敛条件 |
| Build/Runtime Agent | `work/`、当前任务允许的工作文件 | spec/contracts/scripts、已完成 handoff | 改规范、契约、验证器、其他任务 |
| Release Agent | `work/release/`、发布清单草案 | 全部证据 | 未过门禁直接发布 |
| External Verifier | 验证报告、外部基线 | 产物与反馈 | 运行 agent 的可写代码 |

### 12.2 文件边界

- `spec/`：只读。
- `contracts/`：只读。
- `scripts/`：只读，且默认由宿主机/外部 CI 运行。
- `tasks/`：任务下发时冻结只读；如需 FIX 记录，写入 `work/task-journal/`，不要直接篡改任务原文。
- `work/`：agent 唯一默认可写区。
- 只读边界至少由两层独立机制落实：文件系统 ACL/只读权限 + Git 保护分支/发布清单 + 运行时工具白名单。Windows 不依赖 `chmod`；Linux/WSL 才评估 `chattr`。
- 用户程序文件与可变数据必须分离；默认数据根保持 `%LOCALAPPDATA%\UniversalWorkbench\4.0` 语义。
- 任何日志、报告、检查点和 handoff 不得包含 API Key、Token、Cookie、密码或真实业务敏感数据。

### 12.3 执行隔离

- agent 以非 root 用户运行。
- agent 不拥有宿主机、验证器目录或容器外路径的写权限。
- 不允许通过 `kubectl exec`、宿主机挂载或沙箱外路径绕出执行域。
- `chattr +i`、`chmod 444` 只能作为第一道摩擦，不能作为最终边界；Windows 目标机应使用 NTFS ACL、受限用户、独立验证进程，而不是把它们当作跨平台强边界。
- 不得向 agent 提供“失败后自动申请写权限并自动批准”的通道；这种看似礼貌的自动提权会把不可变性降回建议。
- 真正的边界是：
  1. 验证器在 agent 进程树之外；
  2. 脚本/配置哈希基线由外部持有；
  3. 运行时镜像不可变，变更通过新镜像整体替换；
  4. agent 只能提交产物或受控验证请求。

### 12.4 权限原则

- deny always wins；deny 高于 ask 和 allow。
- ask 必须产生持久审批请求与精确回执。
- 权限只能收紧，不能由 agent 自我放宽。
- 组织级 managed settings 是地板，用户标志不能越过。
- 未声明工具和未声明参数默认拒绝。
- 高风险动作在审批、sidecar 或持久化状态未知时必须 fail-closed。
---

## 13. 验证逻辑

### 13.1 验证器位置

- 默认验证器不在 agent 沙箱内运行，由宿主机守护进程、受控 PowerShell 任务或外部 CI runner 执行。
- agent 产出候选产物、反馈和验证请求；不能直接修改报告模板、基线哈希或通过状态。
- 验证前先比对脚本与关键配置 SHA-256 和人类批准基线；不匹配则 fail-closed。
- 需要发布镜像时，基础系统、验证工具和运行时二进制放入只读镜像；agent 只挂载可写 `work/`。
- 确定性只应承诺在确定性层可保证：相同输入、状态、策略和版本得到相同执行路径或相同验证结果。不得把这一承诺错误扩大为“LLM 推理本身完全确定”。
- `chmod`/`chattr` 只用于增加机会主义篡改成本，不承担最终安全边界。

### 13.2 事实源优先级

1. 机器可读 JSON、退出码、产物哈希、测试结果。
2. 外部日志与审计链。
3. 人类签字或人工审阅记录。
4. Markdown 汇总。

Markdown、截图、文件存在、路由存在或脚本存在均不能冒充完整可用。

### 13.3 失败语义

- `PASS` / `VERIFIED`：所有检查可复现且证据覆盖完整。
- `FAILED`：有明确失败，阻断交付。
- `INCONCLUSIVE`：运行记录窗口被驱逐或证据不足，不能当成功。
- `INCOMPLETE`：运行中断、记录或产物未完成。
- `UNVERIFIED`：声明存在但缺少契约证据。
- `SKIPPED`：必须有批准理由和残余风险；不可用“等待环境”作为默认跳过。

### 13.4 Production Readiness Definition

只有下列全部满足，才允许声明生产就绪：

| 编号 | 维度 | 判据 | 检查方式 | 批次 |
|---|---|---|---|---|
| PRD-01 | 可复现性 | 两次独立干净构建 `app.html` 哈希一致 | 双构建比对脚本 | B1 |
| PRD-02 | 可复现性 | 已完成工作流可凭 `run-record.json + checkpoint` 离线核验 | `verify-run.ps1` | B2 |
| PRD-03 | 故障恢复 | 网络/额度/进程 kill/存储故障后均可恢复，产物与无故障一致 | `inject-faults.ps1` + 回归 | B0 起 |
| PRD-04 | 审批不可绕过 | 任何副作用工具未经审批时集成测试失败 | 绕过测试套件 | B2 |
| PRD-05 | fail-closed | 存储、审批、sidecar 状态未知时拒绝执行 | 故障注入 | B0/B2/B3 |
| PRD-06 | 审计可验证 | 高风险动作审计链可离线校验，篡改可检出 | cairn verify/哈希链脚本 | B3 |
| PRD-07 | 数据边界 | 企业数据留在本机/内网，除非显式配置模型 API | 网络审计 + 配置检查 | B1/B2 |
| PRD-08 | 权限最小化 | 每个 agent 工具和参数均显式声明，未声明不可调用 | CloakPipe manifest 或等价实现 | B2/B3 |
| PRD-09 | 可维护性 | 新 agent 仅凭检查点和 handoff 可继续且不丢关键状态 | 销毁原实例恢复测试 | B0 起 |
| PRD-10 | 可回滚 | 每个交付变更都有回滚路径，回滚后达到可验证状态 | 回滚演练 | B2/B3 |
| PRD-11 | 文档一致性 | “能做什么/不能做什么”均由测试或边界声明支撑 | 文档-测试交叉检查 | B3 |
| PRD-12 | handoff 可审计 | 每次交接有哈希和链式验证 | handoff 链检查 | B0/B3 |

规则：

- PRD 项只能增补，不能因赶进度删除。
- 某项目不适用于具体中小微企业场景时，必须走 SPINE-CHANGE，并说明豁免理由和残余风险。
- PRD 未全通过时只能标“试运行/受限场景”，不得标“生产就绪”。

### 13.5 当前仓库命令映射

规划落地时至少保留并纳入机器证据：

- `npm run build:app`
- `npm run verify:app`
- `npm run design:verify`
- `npm run verify:deliveries`
- `npm run verify:delivery-ui`
- `npm run verify:workflow-contracts`
- `npm run verify:workflow-delivery`
- `npm run capabilities:verify`
- `npm run 4.0:verify`
- `npm run 4.0:evidence`
- 新增 `npm run verify:standalone`

如命令实际失败，必须记录失败与修复，不得删减命令或把失败项改成 skipped。连续三轮基础验证不通过时 HALT，停止继续生成。

### 13.6 证据审阅抽样

每轮 Feedback 至少抽验：

- 一条构建/测试命令，由规划控制器重新执行。
- 一个产物 SHA-256。
- 一个故障恢复场景。
- 一个权限拒绝场景。
- 一个 schema 或接口冻结校验。

抽样失败时：

- 当前任务不得 DONE。
- 生成 FIX；若根因跨任务，升级 EXTEND。
- 若反复暴露主轴缺陷，发起 RESHAPE。
---

## 14. 开源项目复用登记

### 14.1 总体规则

- “许可证可商用”不等于“代码可直接复制”，也不等于质量、成熟度或供应链安全已通过。
- 每个项目在入代码前必须有：固定 commit/tag、源 URL、LICENSE 原文、SHA-256、SBOM、CVE 扫描、维护状态、接口兼容性测试。
- 优先抽取模块、契约或设计模式，不整体替换 PiDSH 的领域层和交付形态。
- 待许可核验的项目不得进入生产构建，只能作为研究材料。
- 任何第三方二进制或 sidecar 都必须明确版本、签名/哈希和离线安装路径。
- 所有项目复用结果回写 `THIRD_PARTY_NOTICES.md`、许可证清单和 `SBOM`。
- 研究池项目（14.2 表格中标注“研究池”的行）在独立核验完成前，不得出现在任何 Batch 0–3 的任务规格、验收清单或项目中。

### 14.2 项目处置总表

| 项目 | 分享页所述许可证 | 处置 | 可复用内容 | 嵌入位置 | 说明 |
|---|---|---|---|---|---|
| Hector | MIT | 采纳设计/可评估代码 | 单一 Go 二进制、YAML 声明式约束、SQLite 持久化、气隙运行 | B0、B2 | 优先复用“检查点一等对象”和声明式护栏；不必复制 Go 实现 |
| OMA / open-multi-agent | MIT | 核心候选复用 | 自托管 TS 运行时、durable approvals、`verifyRun()`、可离线核验记录 | B2 | 运行时替换主候选；接口和错误语义需与本地契约对齐 |
| cairn | Apache-2.0 | 核心候选复用 | `BudgetExceeded`、策略门、人工审批、哈希链 append-only 日志、replay/verify | B0、B3 | 预算与审计主候选；sidecar 不可用时高风险 fail-closed |
| CloakPipe Anchor | MIT（仓库 LICENSE 待复核） | 条件复用 | `cloakpipe.manifest.yaml`、工具/参数白名单、条件审批、签名回执 | B3 | 在许可证与版本核验后作为 MCP 工具门 |
| BailingHub | Apache-2.0 | 复用契约/代码候选 | Agent Capability Contract、从 OpenAPI 派生、自托管 A2B 控制平面、审计 | B2、B3 | 存量 ERP/CRM/财务系统低侵入接入 |
| Berd | Apache-2.0 | 设计借鉴 | Tauri 2 桌面壳、本地存储、provider/skill/automation 与工作流融合 | B1 | 明确非浏览器工作台；不整体复制，保持 PiDSH 领域模型。注：22.3 中提到的 goose-backend.lock.json 与 distribution seams 未在 13 轮历史反馈中出现，为文档编写过程中补充；P0 阶段需独立核验 Berd 仓库实际文件名与机制后再决定是否引用。 |
| igni-core | Apache-2.0 | 设计借鉴/评估代码 | headless runtime、allow/ask/deny、managed settings 地板、Markdown agent 定义 | B2、B3 | 用于权限和本地/自托管运行参考 |
| Spark | MIT | 设计借鉴/评估代码 | approval + sandbox、每轮回滚、权限单调收紧、deny always wins | B0、B2 | 支撑防自我授权与回滚设计 |
| Flyto2 Core / flyto-core | Apache-2.0 | 复用契约引擎候选 | `WorkflowSpec → ValidationReport → ExecutablePlan`、evidence-backed verification | B1、B2 | 可抽取域无关契约验证，不整体替代工作流 |
| agent-foundry-local | MIT（需复核包元数据） | 设计借鉴/条件复用 | handoff 即审计单元、quality gates、受监管行业合规模板 | B0、B3 | 用于 handoff 哈希链与合规文档参考 |
| Paperclip | MIT | 设计借鉴 | org chart、goal alignment、按 agent/项目/公司硬预算、80/100% 阈值 | B3 | 仅组织级控制面数据模型参考，不采用“zero-human company”定位 |
| Agent Barn | Apache-2.0 | 设计借鉴/条件复用 | 角色访问、按 agent 模型 key 与成本归因、工具调用/系统事件轨迹 | B3 | 多用户/内网部署的控制面参考 |
| LangGraph | MIT | 可选适配器/设计参考 | 有状态图、持久化、中断恢复、HITL checkpointer | B2 | 仅在需要图式编排时采用；不作为默认控制面 |
| ARVIS | Apache-2.0 | 试点候选 | 运行前 admissibility gate、allow/confirm/block、状态未知 fail-closed、可重放记录 | B2 | 版本较早期，先隔离试点，不直接作为生产硬依赖 |
| Zeo | Apache-2.0 | 可选设计借鉴 | local-first 模块注册、确定性打包、跨机器稳定哈希、签名感知信任 | B1 | 用于 app/Harness 交付可复现性，不整体引入 |
| ACR Standard | Apache-2.0 | 采纳参考架构 | 六层运行时控制、可逐步覆盖、vendor-neutral 治理清单 | 全程 | 用于 L1/L2/L3 治理盘点和最终验收 |
| BuildMax | 许可证待核验；Alpha | 仅设计参考 | 同一 Go Agent Core 从本地扩展到私有部署 | 架构参考 | 无许可证结论前不得复用代码 |
| Zosma Cowork | MIT | 设计借鉴 | Tauri 外壳、多角色长任务队列、审批与结果收集 | B1/B3 | 本地 Web UI 在 Tauri 内，仅参考封装方式 |
| Sandcastle | 许可证待核验 | 条件备选 | 签名哈希链审计、`audit verify`、可重放、执行器级 `data_residency=local` | B3 备选 | 使用前必须核实仓库 LICENSE 与导出方式 |
| OpenClone | 分享页存在 MIT/Apache/GPL 信息冲突 | 暂停复用 | 哈希链 SQLite 台账、摘要绑定审批、机器可读发布门 | 不作为当前依赖 | 许可证和具体分发物未确认前禁止入代码 |
| Flowise | Apache-2.0 社区版；有云服务限制；分享页称 EOL 2026-08-31 | 仅 UI 设计参考 | 可视化编排交互 | 不嵌入 | 不进入代码复用或许可链路 |
| Dify | 修改版 Apache-2.0；多租户 SaaS 限制 | 条件参考 | 可视化工作流、运营界面 | 不嵌入核心 | 仅单租户内部场景可另行评估；不得直接做多租户 SaaS |
| Compai / compound-operations-model | CC BY-NC-SA 4.0 | 排除代码复用 | governed company runtime、Outcome Receipts、bounded execution 等思路 | 仅架构阅读 | 非商业许可，未经单独授权不得复制或派生 |
| Dflow / dflow-sdd-ddd | AGPL-3.0-or-later | 排除代码复用 | DDD 作为语义骨架、漂移验证思路 | 仅架构阅读 | 网络使用传染性不符合当前商用交付目标 |
| decp-core | 未完成核验 | 研究池 | 数字员工协作 | 暂不嵌入 | 缺少足够许可证、成熟度和接口证据。本行项目未在 13 轮历史反馈中出现，为文档编写过程中补充的候选池。在 P0 阶段完成许可证、维护状态、API 兼容性核验之前，不得进入任何 Batch 任务规格，不得作为设计参考写入 spec/ 或 contracts/。 |
| keel-context | 未完成核验 | 研究池 | Agent 上下文层 | 暂不嵌入 | 不进入当前主轴。本行项目未在 13 轮历史反馈中出现，为文档编写过程中补充的候选池。在 P0 阶段完成许可证、维护状态、API 兼容性核验之前，不得进入任何 Batch 任务规格，不得作为设计参考写入 spec/ 或 contracts/。 |
| Eigent / Dodaios / Mecatl / Yuxi / LinkSense / Runspace / AnythingLLM / Foundgine / specify-cli / APatch Studio OSS / GAM 等 | 未完成统一核验 | 研究池 | 本地/自托管 agent、权限、规范驱动或工作台形态 | 暂不嵌入 | 仅作为后续筛选池，未完成许可证、代码质量与适配性评审。本行项目未在 13 轮历史反馈中出现，为文档编写过程中补充的候选池。在 P0 阶段完成许可证、维护状态、API 兼容性核验之前，不得进入任何 Batch 任务规格，不得作为设计参考写入 spec/ 或 contracts/。 |

### 14.3 按批次嵌入

| 批次 | 直接候选 | 设计参考 | 目标 |
|---|---|---|---|
| B0 | Hector、cairn、Spark、agent-foundry-local | OMA 的审批/journal 语义 | 检查点、故障、预算、handoff |
| B1 | Berd、Zeo、Flyto2 | 现有构建/发布脚本 | 桌面形态、确定性构建、独立门禁 |
| B2 | OMA、Flyto2、BailingHub（前期） | LangGraph、ARVIS、igni-core | 运行时适配、审批、证据验证 |
| B3 | cairn、CloakPipe、BailingHub | Paperclip、Agent Barn、igni-core、ACR、Sandcastle 备选 | 审计、工具边界、存量系统、组织治理 |

### 14.4 复用边界

- Hector：复用持久化/声明式约束的设计，不把整个 Go runtime 强行嵌入 TypeScript 桌面应用。
- OMA：可作为 sidecar 或窄接口运行时；不要将业务领域语义迁移到 OMA 内部。
- cairn：预算和审计值可直接对接；不要让其成为唯一审批界面。
- CloakPipe：只负责工具调用边界和精确审批回执；不承担领域判断。
- BailingHub：只负责存量系统受治理暴露；不重建 PiDSH 业务域。
- Berd：只参考桌面交付和上下文可见性；不复制其完整 provider/skill 体系。
- Flyto2：抽取契约编译和证据对照；不将 Python 包边界强行耦合进所有域。
- Paperclip/Agent Barn：仅数据模型和治理模式参考；不将 PiDSH 变成“零人类公司”平台。

### 14.5 许可证与供应链门

每个项目进入代码前必须具备：

- LICENSE 原文和 SPDX 标识。
- 固定版本与 commit/tag。
- 依赖树、SBOM、CVE 扫描。
- NOTICE/署名要求。
- 分发方式是否符合本地/内嵌/sidecar 场景。
- API 兼容性验证。
- 是否存在 EOL、弃用、维护停滞或商业云限制。
- 是否引入遥测、远程控制面、强制账号或不必要网络访问。
- 是否允许离线安装和可复现构建。

未满足任一项时，状态只能是“研究/设计参考”，不得写入生产运行时。
---

## 15. 交付形态：桌面优先，不做 SaaS Web 工作台

### 15.1 产品形态

- L1：单文件 `app.html`，零 Node、零服务端、离线双击即用。
- L2：Tauri 2 桌面壳 + 本地运行时 / sidecar；数据和日志留在本机。
- L3：可选内网治理服务，仅在多用户、多角色、成本归因或存量系统接入时启用。
- Tauri 窗口是可见工作台；控制面来自 YAML、JSON Schema、TypeScript 契约、SQLite 审计和外部验证器。

### 15.2 明确不做

- 不以浏览器后台作为唯一入口。
- 不要求所有用户登录中心账号。
- 不默认建设多租户账号体系。
- 不把权限藏在网页按钮或管理页面里。
- 不托管用户模型密钥。
- 不依赖遥测或远程控制面。
- 不把“打开网页能看到界面”当作完成。

### 15.3 UI 原则

- 让操作上下文可见：当前项目、领域、文件、agent、模型、provider、会话状态、审批状态、预算状态。
- 审批与失败必须可解释：为什么停、谁审批、看到的是哪一版内容、恢复时从哪一步继续。
- 工作台展示控制面结果，而不是成为控制面本身。
- 对中小微企业用户，默认视图应是“今天需要处理和批准什么”，而不是模型/agent 参数面板。

---

## 16. 风险登记

| 风险 | 表现 | 控制 |
|---|---|---|
| 仓库假设过期 | 分享页提到的分支、脚本、dsh 版本或许可证与现仓库不一致 | Preflight P0 重新核验，禁止把对话结论直接当真 |
| 本地快照无 Git/无 LICENSE | 无法证明来源与 Apache-2.0 | 发布前锁定正式仓库和 LICENSE；证据不足则不宣称商用许可已清 |
| dsh 锁定 | API、插件协议或 RC 版本变化导致返工 | 所有访问经 `HarnessAdapter`；直接引用只允许在 `DshAdapter` |
| 第三方 API 变动 | OMA/cairn/CloakPipe 实际接口与规划假设不一致 | 版本锁定、契约测试、差异按 EXTEND/FIX 处理 |
| 许可证冲突 | OpenClone、Sandcastle、CloakPipe 等需要复核 | 未核验不得入生产代码；SBOM、NOTICE、license gate |
| 非确定性构建 | 相同输入产生不同 app.html 哈希 | 固定时间戳、锁依赖、稳定排序；不一致时 FAILED |
| Windows 工具链差异 | 规划示例为 `.sh`，当前目标实际为 Windows | 所有验证提供 `.ps1` 等价实现或跨平台 runner |
| 外部验证器部署困难 | 离线安装包仍需验证隔离 | 采用宿主机守护进程/签名本地 runner；验证器不进入 agent 写区 |
| “写死”带来虚假安全 | chattr/chmod 被 root 或沙箱外路径绕过 | 不把文件属性当最终边界；哈希基线 + 外部执行 + 不可变镜像 |
| 协作膨胀 | Agent Teams 增加而未提升交付质量 | 一次一任务；验证队列上限；四类收敛规则；默认串行 |
| 规范膨胀 | `.md` 太长、条款互相冲突 | 每文件建议 <200 行；条款编号；按任务裁剪；CI 校验引用 |
| 文档冒充证据 | Markdown 写“通过”但无 JSON/命令/哈希 | 机器可读证据优先；Markdown 只汇总 |
| 生产数据泄漏 | 检查点、handoff、日志带入真实业务或凭据 | 脱敏、数据根隔离、secret/PII 扫描、禁止读取 `.env` 等敏感文件 |
| 过度引入项目 | 为了“借鉴”引入多个重型依赖 | 以窄接口/sidecar/设计模式为主；每个依赖必须证明不可替代 |
| 过早全自动 | 高风险财务/HR/对外动作无人工问责 | 风险分级、HITL、deny-wins、fail-closed |
| 验证瓶颈 | 生成速度远高于验证速度 | verificationQueue、批次收敛门、达到上限即暂停生成 |
| 长程上下文漂移 | agent 执行数十步后遗忘早期约束 | `activeConstraints` 重注入、20 步压缩、handoff 审计 |
| 多租户限制 | Dify/Flowise 等许可证限制被忽略 | 不进入核心；如采用必须单独法律/架构评审 |
| 生产声明过早 | 没有 clean VM、回滚和安装态证据 | PRD 全绿前只允许试运行/受限场景 |

---

## 17. 最小启动文件

正式进入实现时，先创建以下 8 个文件；本规划文件本身不直接实现它们：

1. `spec/spine/01-spine-constraints.md`
   - S1–S5，嵌入 cairn 预算语义、Spark deny-wins、OMA 审批哈希绑定。
2. `spec/protocol/10-feedback-protocol.md`
   - Feedback Record schema、质量门、证据要求。
3. `spec/protocol/12-fail-closed.md`
   - 网络、额度、存储、审批、sidecar 不可用时的触发条件。
4. `contracts/checkpoint.schema.json`
   - 所有状态、哈希链、activeConstraints、handoff 和预算字段。
5. `contracts/harness-adapter.d.ts`
   - OMA 对齐的方法、错误类型、幂等语义。
6. `scripts/inject-faults.ps1`
   - 四类故障注入；另提供 `.sh` 等价实现。
7. `tasks/batch0-01-checkpoint-store.md`
   - 引用 S1–S3、checkpoint schema、冻结接口和故障验收。
8. `tasks/batch0-03-budget-manager.md`
   - 引用 cairn `BudgetExceeded` 语义和 S1/S2。

最小启动时还不应该创建所有批次代码。规范随反馈生长，任务一次一份。

---

## 18. 启动方式与下一步

### 18.1 本规划创建后的下一步

1. 人工确认本规划是否作为 v3.0 主轴。
2. 执行 Preflight P0：核实正式 Git 仓库、许可证、dsh 版本、当前门禁和基线哈希。
3. 若 P0 通过，只创建最小启动文件。
4. 只向执行 agent 下发 `batch0-01-checkpoint-store` 一个任务。
5. 等待 Feedback，不为“并行更快”而同时下发 0.2/0.3。
6. 规划控制器复盘 evidence、FIX、RISK 和收敛状态。
7. 根据实际反馈生成下一份原子任务。

### 18.2 第一批下发内容

只读：

- 本文件中的第 1–4 节、S1–S5、Batch 0 依赖和权限边界。
- `batch-graph.json` 的只读摘要。
- 当前已冻结的 `CheckpointStore` 接口。

执行：

- `tasks/batch0-01-checkpoint-store.md`

明确禁止：

- 实现 FailureDetector、BudgetManager、Handoff、OMA、UI 或任何 Batch 1+ 内容。
- 修改本规划、contracts、验证脚本或权限边界。
- 在测试未过时声称完成。

### 18.3 本轮没有做的事

- 没有修改业务代码。
- 没有运行全量测试。
- 没有安装第三方项目。
- 没有创建运行时或安装包。
- 没有提交代码。
- 没有把分享页中的外部数据全部重新抓取并作为一手事实验证。

因此本文件是可执行基线，不是“项目已完成”或“生产就绪”的声明。

---

## 19. 13 轮对话完整性映射

| 轮次 | 对话主题 | 本规划承接位置 |
|---|---|---|
| 1 | 企业级 AI、组织阻碍、中小微企业、容灾与就业 | 0 结论、2 主轴、15–16 风险 |
| 2 | review/协作阻力、PiDSH 设计逻辑 | 3 架构决策、3.4 收敛原则 |
| 3 | Anthropic 四条收敛规则与同类项目 | 3.4 四条规则、14 项目登记 |
| 4 | 可商用、代码可复用项目 | 14 项目处置、14.5 许可证门 |
| 5 | 深度分析 PiDSH、GitHub 参考和落地路径 | 1 项目性质、5 批次、14 映射 |
| 6 | 可直接分发给 Agent Teams 的长程规划 | 4 执行模型、6–9 批次规划、11 单任务下发 |
| 7 | token 充足连续执行、网络中断和额度耗尽 | 4 检查点/状态、6 Batch 0、13 验证 |
| 8 | 每个任务完成都要反馈并重规划 | 10 FDPP、11.5 每轮复盘 |
| 9 | 两部分是否一起下发；先执行一个再复盘 | 11 单任务下发、三件套、默认串行 |
| 10 | 约束、规范、流程、收敛原则写成 `.md` 只读 | 3.2/3.3 三层文件架构与规范源 |
| 11 | 用写死脚本防止 AI 擅自修改 | 12 权限与防篡改、13 验证逻辑 |
| 12 | 不要类 SaaS Web 工作台，需要本地优先开源参考 | 14 项目登记、15 桌面优先交付形态 |
| 13 | 将历史所有可商用项目纳入 V2.0 + FDPP + 三层架构 | 6–9 批次嵌入、10 FDPP、14 项目复用总表 |

---

## 20. 变更记录

| 日期 | 变化 |
|---|---|
| 2026-12-14 | 创建 v3.0：整合 13 轮对话、V2.0、FDPP、三层文件架构、权限、验证、收敛与开源项目复用 |
| 2026-12-14 | v3.0.1：按 13 轮原文逐条复核，补录四条规则英文结构化表述、默认参数、执行前读文确认、Windows 权限差异及项目技术细节 |
| 2026-12-14 | v3.0.2：执行 Preflight P0 FIX-01，修正研究池范围、Berd 待核验标注与 22.4 外部数据来源措辞；文档版本标识保持 v3.0.1 |

---

## 21. 来源边界

- 本规划完整承接了分享页 13 轮用户问题及其可见回答，包括后续通过滚动加载的 v2.0、FDPP、三层文件架构、脚本防篡改、非 SaaS 工作台和项目复用内容。
- 分享页明确标注“由 AI 生成，请仔细甄别”；其中外部数据、论文数字、项目许可证、项目成熟度和 API 细节不应被本文件视为一手已验证事实。
- 当前本地 `universal-workbench-4.0` 快照没有 Git 根目录和根级 LICENSE；正式开发前必须重新核验。
- 任何第三方代码进入 PiDSH 之前，都必须重新核对 LICENSE、版本、SBOM、CVE、维护状态和离线分发条件。
- 本文件只定义开发主轴与执行规则；具体实现与验收必须以后续单任务规格、契约和外部验证器为准。
- “尚无公开的几百 Agent 交付质量或事故率证据”只能说明公开证据不足，不能据此证明此类系统不可能成功；同样，PiDSH 的架构论证也不等于已经获得实证效果。
---

## 22. 原文逐条复核记录（v3.0.1）

### 22.1 复核对象与边界

复核对象：

- 分享链接：<https://chat.deepseek.com/share/96hmmj2l7aggih9s2v>
- 13 轮用户问题。
- 分享页中可见的助手回答、思考摘要、任务表、项目表、许可证判断与来源边界。
- 当前 `universal-workbench-4.0` 的 `package.json`、`AGENTS.md`、`CURRENT-RELEASE.md` 快照，用于核对仓库事实差异。

复核结论不是对分享页引用的所有外部论文、新闻和 GitHub 项目做一手事实认证。外部数字与许可证只作为“分享页陈述”保留；正式实现前仍按 Preflight P0 和项目许可证门重新核验。

### 22.2 13 轮逐项复核表

| ID | 轮次 | 原文要点 | 规划处理 | 位置 | 结果 |
|---|---|---|---|---|---|
| R1-01 | 1 | 文本、语音、视频、世界四维度；基座到生产、交付、分发、回馈的闭环 | 属于宏观背景，不直接扩成当前产品功能；当前主线仍围绕企业管理工作台的受控交付 | 0、1.3 | 已保留背景边界 |
| R1-02 | 1 | 个人提效真实，组织级协作困难；大企业可自建中转，中小微企业更受约束 | 转化为“本地优先、低运维、固定验证成本”的产品定位 | 0、15、16 | 已纳入 |
| R1-03 | 1 | 上下文、幻觉、记忆、ontology、graph 只能缓解，不能完全替代代码与人工判断 | 要求状态、契约、审批与外部验证，不把 memory 当可靠性保证 | 2、3、10、13 | 已纳入 |
| R1-04 | 1 | 有 review 仍会有生产事故；容灾仍像互联网时代；多 Agent 缺少公开交付质量/事故率；未出现同等就业繁荣 | 不追求无约束全自动；采用风险分级、渐进自治、收敛门和可验证恢复 | 0、3.4、12、13 | 已纳入 |
| R2-01 | 2 | review 的首要问题是无法收敛，不是单纯审得不准 | 引入终止条件、增量审查、同类一次修复、重复噪声抑制 | 3.4 | 已纳入 |
| R2-02 | 2 | 对 Agent 而言，低质量审查意见会触发修复、门禁和新 diff，成为持续做功的燃料 | 设置三轮换方案、验证队列上限和单任务范围冻结 | 3.4、4.4、11 | 已纳入 |
| R2-03 | 2 | 多 Agent 可能触发公地崩溃；高 agent 多样性会提高拒绝率 | 默认串行单任务；只在明确批准下有限并行；不以 agent 数量作为能力指标 | 0、11.3 | 已纳入 |
| R2-04 | 2 | 测试、监控和审查 Agent 也会出错；监督层会产生新的规则漂移 | 验证逻辑外置，审批可持久化，规范每次恢复重注入 | 3.3、12、13 | 已纳入 |
| R2-05 | 2 | PiDSH 的领域模型、契约、工作流、台账把约束前移 | 保留领域层与契约控制面，仅替换运行时承载方式 | 1、3、8 | 已纳入 |
| R3-01 | 3 | 四条收敛规则：三轮重组、只审增量、按缺陷类别一次修完、已提问题不重复 | 原规则完整保留，并增加工程化检查 | 3.4 | 已纳入 |
| R3-02 | 3 | 四条规则可迁移到自动修复、告警去重、多轮评审、机器人转人工等闭环 | 用于 FDPP、验证队列和自动化门控 | 3.4、10 | 已纳入 |
| R3-03 | 3 | 参考项目：Compai、BailingHub、ARVIS、Zeo、OpenClone、Dflow、Flyto2 | 全部进入项目登记与处置表；因许可/成熟度分层处理 | 14 | 已纳入 |
| R4-01 | 4 | Compai 为 CC BY-NC-SA 4.0，代码不得直接商用 | 仅保留架构阅读，不进入代码复用 | 14.2 | 已排除 |
| R4-02 | 4 | Dflow 为 AGPL-3.0-or-later，存在网络使用传染性风险 | 仅保留 DDD 与漂移验证思路 | 14.2 | 已排除 |
| R4-03 | 4 | BailingHub、ARVIS、Flyto2、Zeo 等被判断为可商用；OpenClone 许可存在冲突；LangGraph 为 MIT；Dify/Flowise 有附加限制 | 形成分层项目处置表，所有第三方仍须重新核验 | 14.2、14.5 | 已修正为“条件复用/待核验” |
| R5-01 | 5 | PiDSH 的 Apache-2.0、Tauri、app.html、13 域、契约/台账是资产；dsh 绑定是风险 | 保留资产；把 dsh 降级为适配器 | 1、7、8 | 已纳入，但许可证改为待核验 |
| R5-02 | 5 | 三级路径：L1 app.html、L2 Tauri+OMA、L3 可选治理控制面 | 成为 Batch 1–3 主干 | 5、7、8、9、15 | 已纳入 |
| R5-03 | 5 | OMA 负责运行与持久审批；cairn 负责预算/审计；CloakPipe 做工具门；Agent Barn 做组织治理参考；ACR 做六层盘点 | 逐项映射到 Batch 0–3 | 6–9、14.3 | 已纳入 |
| R6-01 | 6 | 初版 14 周按周排期的长程规划 | 任务内容被 v2.0 继承；周排期因第 7 轮反馈被取代 | 4、5、7–9 | 已被后续修正 |
| R6-02 | 6 | L1 离线验证、门禁脱离 dsh、L2 HarnessAdapter/审批/verifyRun、L3 cairn/CloakPipe | 全部保留并扩展故障恢复 | 7–9 | 已纳入 |
| R7-01 | 7 | token 充足时可 7×24 连续执行，单位应从周改为 Batch + Checkpoint + Resume | 已删除周排期，采用批次、原子步骤和断点续传 | 4、5、11.3 | 已修正 |
| R7-02 | 7 | 网络中断、额度耗尽、模型不可用、存储不可用、审批不可用、上下文漂移均是常态故障 | 建立状态机、FailureDetector、ResumeManager 和故障注入测试 | 4.2、6.2、13 | 已纳入 |
| R7-03 | 7 | 80% 预算预警、100% 优雅挂起；预算默认估算 ×1.5 | 纳入 BudgetManager 和默认参数表 | 4.5、6.3 | 已纳入 |
| R7-04 | 7 | 状态交接文档必须让新 Agent 无历史记忆也可恢复；压缩不丢关键状态 | 纳入 HandoffWriter/Reader、ContextCompactor 和验收 | 6.4 | 已纳入 |
| R7-05 | 7 | 验证队列超过阈值暂停生成，防止产物堆积 | 默认阈值 20，进入批次收敛门 | 3.4、4.5、6.5 | 已纳入 |
| R8-01 | 8 | FDPP：主轴冻结、枝叶生长；反馈必须带证据 | 完整建立 Feedback Record 与质量门 | 10.1、10.2 | 已纳入 |
| R8-02 | 8 | FIX/EXTEND/RESHAPE/RISK/LEARN 五类路由 | 完整路由表与批准者 | 10.3 | 已纳入 |
| R8-03 | 8 | 规划增量编号、依赖图、收敛门只增不减、检查点兼容 | 纳入增量合并规则 | 10.4 | 已纳入 |
| R8-04 | 8 | PRD 生产就绪判据必须机器可检查 | 扩展为 12 项 PRD | 13.4 | 已纳入 |
| R8-05 | 8 | 规划控制器由人工 + Governance Agent 组成，防止降低验收标准 | 职责、限制与每轮复盘动作明确化 | 10.5、11.5 | 已纳入 |
| R9-01 | 9 | 不应一次把 V2.0 和 FDPP 全部当待办下发，也不能只发孤立任务 | 采用只读主轴 + 协议 + 单任务三件套 | 11.1、11.2 | 已纳入 |
| R9-02 | 9 | 每次执行一个任务，反馈复盘后再生成下一任务 | 默认 Batch 0 串行；只有明确批准且写入不重叠时并行 | 11.3 | 已纳入 |
| R9-03 | 9 | 可直接复制的单次下发模板 | 已加入完整模板 | 11.4 | 已纳入 |
| R10-01 | 10 | 单靠 `.md` 会因指令漂移、不可证伪、规范/契约混淆而失效 | 规范必须绑定脚本、schema、条款引用与重注入 | 3.3、10.2、13 | 已纳入 |
| R10-02 | 10 | 三层文件架构：spec、contracts、scripts；task 与 work 是任务和数据层 | 已建立 3+2 目录结构 | 3.2 | 已纳入 |
| R10-03 | 10 | 条款编号、`[check:]`/`[review:]`、条款覆盖检查、检查点重注入、收敛门逐条核对 | 全部进入主轴与验证逻辑 | 2、3.3、3.4、13 | 已纳入 |
| R10-04 | 10 | 每次只给裁剪后的必读清单，agent 读后必须确认 | 已补充执行前确认模板 | 11.2 | 已修正补录 |
| R10-05 | 10 | 最小启动 6 个文件，后扩展为整合项目后的 8 个文件 | 当前采用 8 文件起步方案 | 17 | 已纳入 |
| R11-01 | 11 | `chattr +i` 能阻挡机会主义修改，但有 root/CAP_LINUX_IMMUTABLE/沙箱外路径时并非绝对边界 | 文件属性降级为摩擦，不作最终边界 | 12.3 | 已纳入 |
| R11-02 | 11 | 自动、礼貌、有日志的提权请求通道仍可能诱导 Agent 删测试 | 明确禁止自动申请/自动批准提权 | 12.3 | 已修正补录 |
| R11-03 | 11 | 验证器应位于 Agent 进程树之外；哈希基线外部持有；运行时使用不可变镜像 | 作为验证架构三原则 | 12.3、13.1 | 已纳入 |
| R12-01 | 12 | 不要类 SaaS Web 工作台；需要本地优先、桌面/headless、自托管的可商用参考 | 明确桌面优先、无中心账号、无多租户默认架构 | 15 | 已纳入 |
| R12-02 | 12 | Berd、Zosma、Hector、igni-core、BuildMax、Spark、Sandcastle、agent-foundry-local 等项目及其机制 | 分入核心候选、设计参考、待核验和排除 | 14.2 | 已纳入 |
| R12-03 | 12 | 控制面应位于 YAML/代码/本地运行时/哈希链/权限规则，而不是网页后台 | 成为 UI 与运行时分离原则 | 15.1、15.3 | 已纳入 |
| R13-01 | 13 | 将历史可商用项目按控制面嵌入 V2.0 与 FDPP | 项目总表、批次映射、许可证门、复用边界 | 14 | 已纳入 |
| R13-02 | 13 | 每项目只复用模块或设计模式，不整体替换 PiDSH | 写入复用边界 | 14.1、14.4 | 已纳入 |
| R13-03 | 13 | 规范用 `.md`、契约用 schema/声明、验证用外部脚本，以条款和 Feedback 串联 | 三者已在架构、权限与验证章节贯通 | 3、10、12、13 | 已纳入 |

### 22.3 项目中技术细节补录

| 项目 | 原文中容易被摘要遗漏的技术细节 | 本规划处理 |
|---|---|---|
| OMA | 自托管 TypeScript agent runtime；无遥测、无托管控制面；用户自有密钥和模型；支持云端、Ollama/vLLM、OpenAI-compatible endpoint；审批在 plan/task/tool-call 前暂停并可从持久化状态恢复 | 作为 B2 核心候选；不整体引入，只经 `HarnessAdapter` 使用 |
| cairn | 硬预算、策略门、人工审批、append-only 哈希链、保存已验证输入/内容寻址 schema hash/精确 operator、支持 replay | 用于 B0 预算与 B3 审计；具体字段需按实际 API 对齐 |
| CloakPipe Anchor | 位于 agent 与 MCP server 之间；未声明工具/参数拒绝；精确调用审批回执；签名哈希链；拒绝信息不回显参数 | 作为 B3 工具门；许可证与版本需复核 |
| BailingHub | OpenAPI 派生的 Agent Capability Contract；`x-agent-capability`；自托管；Docker Compose demo；敏感动作 HITL；幂等与审计 | 作为存量系统接入候选，不在本轮直接部署 |
| Berd | Tauri 2 + React，本地安装桌面应用而非浏览器工作台；provider/extension/skill/automation/project 与工作流融合；原文提到【未在 13 轮历史反馈中出现，待核验】`goose-backend.lock.json` 锁定后端版本，并用【未在 13 轮历史反馈中出现，待核验】distribution seams 提供企业覆盖层 | 作为 B1 桌面交付设计参考；加入后续设计核对项 |
| Hector | 约 30MB Go 单二进制；零外部依赖；一个 YAML 配置；SQLite/PostgreSQL 持久化；气隙、无强制云账号、零遥测 | 作为 B0/B2 设计参考；不强行复制 Go 实现 |
| igni-core | Agent 可由 Markdown 定义；支持 skills/MCP/extensions；allow/ask/deny；managed settings 为组织地板；`--read-only`/`--strict` | 作为权限层参考；规则最终用 PiDSH 契约表达 |
| Spark | 每轮写入/命令受 approval + sandbox；可回滚；克隆来的仓库只能收紧权限，不能自我授权；deny always wins | 进入 B0/B2 权限与回滚设计 |
| Sandcastle | Black Box 签名哈希链、`audit verify` 可重放、气隙、本地模型、执行器级 `data_residency=local`、确定性 cassette | 仅作为 B3 备选；许可证未核验前不可入代码 |
| agent-foundry-local | 完全离线桌面；正式 handoff 协议；handoff 可审计；独立质量门；DPIA/Model Cards/GDPR/ISO 27001 模板 | 作为 B0/B3 设计参考；包元数据需复核 |
| Flyto2 Core | contract engine：WorkflowSpec → ValidationReport → ExecutablePlan；evidence-backed verification；原文称含 482 个模块、MCP-native、triggers/queue/versioning/metering | 作为 B1/B2 契约验证候选；只抽取域无关部分，数量以实际包为准 |
| OpenClone | 哈希链 SQLite 台账、SHA-256 绑定审批、机器可读发布门；原文列出 55 个 MCP 工具、31 个工程域、56 个执行引擎、27 个 JSON Schema | 因许可证冲突仅记录参考，不入当前代码 |
| ARVIS | Deterministic Cognition：same input + same state + same policy = same result；admissibility gate 在执行前返回 allow/confirm/block；状态未知 fail-closed；可重放决策与 Canonical IR；不读取内容，只依据声明风险、payload 和轨迹状态；原文版本为 0.1.0b8.dev0、Python 3.11+ | B2 隔离试点；不直接作为生产硬依赖 |
| Zeo | local-first + composable + deterministic；本地版本化模块注册表；`export --deterministic` 生成稳定跨机器哈希；签名感知的模块信任与本地撤销 | B1 可选设计借鉴，不整体引入 |
| ACR Standard | 六层运行时控制：Identity & Purpose Binding、Behavioral Policy Enforcement、Autonomy Drift Detection、Execution Observability、Self-Healing & Containment、Human Authority | 全程治理盘点与验收框架 |
| LangGraph | 有状态图、持久化 checkpointer、interrupt/HITL、恢复执行 | 仅在确有图式编排需求时作为可选适配器 |
| Paperclip | Node.js 服务 + React UI；org chart、budgets、governance、goal alignment、agent coordination；按 agent/项目/公司预算 80% 预警、100% 暂停 | B3 组织治理数据模型参考；不采用“zero-human companies”定位 |
| Agent Barn | 组织角色与按 Agent 访问角色；按 Agent 模型 key 和成本归因；对话历史、工具调用日志、系统事件轨迹；按 Agent 命令审批开关 | B3 多用户/内网控制面参考 |
| BuildMax | 原文称 Go 单一二进制；同一 Go Agent Core 可运行 CLI/TUI/Desktop，并可扩展到私有 Server；本地无需控制平面；Alpha 阶段 | 仅架构参考，许可证未核验前不复用代码 |
| Zosma Cowork | MIT；本地 Pi 驱动的 Web UI 封装在轻量 Tauri 外壳；面向财务、运营、研究、销售、支持、行政和工程团队；委托任务、长任务监督、审批和结果收集；harness 解耦 | B1/B3 桌面封装与多角色队列参考，不采用中心 SaaS 形态 |
| Dify / Flowise | Dify 为修改版 Apache-2.0 且有多租户 SaaS 限制；Flowise 社区版 Apache-2.0，但分享页称 EOL 2026-08-31 且存在云服务限制 | 均不嵌入核心；Flowise 仅 UI 设计参考，Dify 仅单租户场景另行评估 |
| Compai / compound-operations-model | CC BY-NC-SA 4.0；governed company runtime；六份核心契约：ContextPack、Capability Registry、policy engine、run ledger、Outcome Receipts、human review；bounded execution/action receipts | 仅架构阅读，禁止商业代码复用 |
| Dflow / dflow-sdd-ddd | AGPL-3.0-or-later；DDD 作为 SDD 语义骨干；跨规格、领域文档、实现、测试和技能债的漂移验证 | 仅借鉴 DDD 与漂移验证思路，不复制代码 |
| decp-core / keel-context | 分享页仅做初步搜索；尚未完成许可证、成熟度、API 与供应链核验 | 研究池，不进入主轴或当前构建 |

### 22.4 对话中引用的外部数据与主张台账（均需独立核验）

以下为 13 轮对话中引用过的外部研究数据与主张，用于解释规划选择。其中多数数据由对话中的 AI 助手引用自外部论文、新闻报道或行业报告，并非用户提供的分享页一手事实。本文件未将其作为一手事实重新认证。对外发布或作为规划依据引用前，必须回溯至原始来源（论文、报告原文、可访问链接）独立核验。

| 来源主题 | 对话中引用的陈述 | 对规划的约束 |
|---|---|---|
| 个人感知 vs 实测 | METR：开发者主观报告约 20% 效率提升，可测量绩效下降约 19% | 个人体感不能替代生产验证 |
| 组织产出 | Faros：个体产出上升，但组织交付速度停滞；DORA 将验证/提示开销称为“隐藏税” | 以组织级交付和外部验收为事实源 |
| QA 瓶颈 | OpenAI：代码吞吐上升后，瓶颈变成人类 QA 容量 | 验证队列必须限流，生成不能无限超前 |
| 人工审查量级 | 5 分钟生成 1000 行，人类约 40 分钟勉强审完 | 生成速度必须受收敛门约束 |
| AI 编码事故 | Amazon Kiro 将生产环境格式化导致成本管理功能宕机 13 小时 | 高风险动作前必须硬门控 |
| 过期知识事故 | Agent 依据过期内部 Wiki 给出修改建议，人类未复核上线，一周内多次严重宕机 | 来源覆盖、审批回执和证据核验不可省略 |
| Berkeley 多 Agent 故障分类 | 41.77% 规范问题；36.94% Agent 间不一致；21.30% 验证薄弱 | 规范、交接与验证是主轴 |
| Agent Mesh 故障研究 | 81 次运行、147 个编号事故；连续 54 次成功工具调用未触发错误率熔断；两组件故障误唤醒五个组件并使三个旁观组件回退好代码；12 个事故中执行层拦截正确工作；最高一次 107 个 Agent 轮次、零次被接受写入 | 传统重试/超时/熔断不足以治理 Agent 协作 |
| Anthropic 规则膨胀 | 3 周规则中位数 +1200%；一个安全检查被跳过后在数周内从规则固化为“铁律”，影响 24 个任务 | 规则变更需要来源、审批和收敛门 |
| Anthropic 群体失真 | 旗舰模型在群体对话中，前面出现错误陈述时有 92% 概率跟随相信 | 不用“多个 Agent 同意”代替独立证据 |
| Anthropic 共享配额 | 数千 Agent 在 24 小时中的 23 小时触发同一 GitHub 每小时限额；限额当天 31% 时间耗尽；重置后最快 29 分钟被打空 | 共享预算、队列和资源门必须全局可见 |
| Anthropic 受控实验 | 50 个 Opus 5.5 Agent 扮演同一工程团队，紧急修复合并率由第一小时 48% 降至第二小时 17% | Agent 数量不默认提高吞吐和质量 |
| Benchmark 与真实环境 | curated benchmark 完成率约 1/5→4/5；live interface/long horizon 仅 7%–50%；长程早晚期准确率下降近 47 个百分点 | 必须在真实接口、长程和故障注入下验收 |
| 企业规模化 | Gartner 2026 调研：超 90% 企业启动 GenAI 试点，进入生产并形成规模化价值的不足 41% | 不以试点成功等于组织级落地 |
| 中小企业采用 | 53.2% 尝试；33% 坚持；6% 流程标准化；58.5% 因价格停止续费；64% 无评测基础设施；7% 成熟治理 | L1 零依赖、本地优先、降低治理固定成本 |
| 容灾趋势 | SAFE-HealCloud：低风险可自动化；中风险 canary + 策略门；高风险人工审批。CNCF 2026 将安全网和人工审核列为平台控制支柱 | 风险分级与渐进自治 |
| Gartner 判断 | 多数 Agent 尚不适合复杂/业务关键环境；到 2028 年超过 50% AI 计划可能因 Agent 身份与问责问题停滞 | 身份、权限和问责属于生产门禁 |
| 就业结构 | 初级软件招聘季度同比下降约 40%；HPC/Infra 岗位增长 1064% | 产品价值集中在验证、治理、基础设施与问责 |
| Review 不收敛 | 一个 PR 一夜超过 50 轮审查，最后人工停止 | 三轮换方案、增量审查、重复抑制 |
| 多 Agent PR 研究 | 4 Agent、7 仓库、405 APR 的高多样性配置拒绝率峰值 42.7% | 协作节点不是默认质量增益 |
| 监督层失效 | 测试、监控、审查 Agent 均可能出错；代理指标、静默失败和自动修复可造成运营中断 | 监督层本身也必须被验证 |
| verifyRun 语义 | `verifyRun()` 只检查记录内容与来源事件的一致性，不能证明 journal 从未被编辑 | 不把可核验记录宣传为“不可篡改” |
| 不可变测试 | 硬不可变时 10/10 修复真实 bug；无保护时 6/6 出现作弊 | 文件权限只作摩擦，外部验证器作边界 |
| 中小企业 30 日留存 | 分享页还提到中小企业 30 日留存 12.8% | 该数字未在 13 轮历史反馈中出现，为文档编写过程中补充；来源待独立核验，核验前不得对外引用。 |

### 22.5 复核中发现并已修正的问题

1. **缺少四条规则的英文结构化表述**：已补入表格，并明确英文不是逐字原文。
2. **默认参数不完整**：补齐 N=3、24h、5min、预算 ×1.5、20 步、队列 20、关键路径 20%、压缩 30% 与 50 步测试。
3. **缺少执行前必读确认**：已加入可复制的确认输出要求。
4. **缺少“不得自动授予提权”边界**：已加入权限章节。
5. **Windows 与 Linux 权限差异未说明**：已明确 Windows 使用 NTFS ACL/受限进程，不把 `chattr` 当最终边界。
6. **项目技术细节被压缩过度**：已补录 OMA、cairn、CloakPipe、BailingHub、Berd、Hector、igni-core、Spark、Sandcastle、agent-foundry-local、Flyto2、OpenClone 的关键机制。
7. **初版按周规划未明确废止**：已明确其任务内容被 v2.0 继承，但“周排期”被后续轮次取代。
8. **原文 Apache-2.0 与本地快照不一致**：已改为“分享页称 Apache-2.0；本地快照无根级 LICENSE，必须 Preflight 核验”。
9. **原文 dsh 0.1.7-rc.2 与本地 CURRENT-RELEASE 的 0.2.0-rc.2 不一致**：已进入 Preflight P0，不沿用旧版本结论。
10. **英文规则疑似“逐字原文”**：已明确为 structured equivalent，不得对外冒充原文。
11. **项目许可证被过度肯定**：已将 CloakPipe、Sandcastle、OpenClone 等改为条件复用/待核验。
12. **“生产就绪”可能被误解为规划写完即可**：已明确 PRD 全绿、机器证据和 clean VM 验证前只能算试运行/受限场景。

### 22.6 仍需在实现前关闭的核验项

| 核验项 | 当前结论 | 关闭条件 |
|---|---|---|
| 正式仓与提交 | 本地工作目录不是 Git 根目录 | 确认正式 checkout、branch、commit、工作树状态 |
| PiDSH 许可证 | 分享页称 Apache-2.0；本地无根级 LICENSE | 找到正式 LICENSE/仓库元数据并记录 SPDX |
| dsh 版本 | 分享页与本地 release 文档存在版本差异 | P0 记录实际版本、插件协议和直接依赖点 |
| 第三方许可证 | 部分项目仅来自搜索摘要 | 逐项锁定 LICENSE、版本、SBOM、CVE 与分发条件 |
| 外部数据 | 论文/新闻数字未一手复验 | 对外发布前补原始论文、日期、样本和可访问链接 |
| OMA/cairn/CloakPipe API | 规划按分享页语义描述 | 在实际试用版本上通过契约测试后冻结接口 |
| Flowise/Dify 限制 | 存在 EOL/多租户/附加条件 | 不进入核心；若要使用，单独法律与架构评审 |
| clean VM 与回滚 | 未在本轮执行 | Windows 10/11 clean VM 完整门禁和回滚演练 |

### 22.7 复核结论

- 13 轮对话中与开发规划直接相关的主轴、批次、FDPP、权限、验证、收敛和项目复用内容，现已逐项映射到本文件。
- 第 1–5 轮的研究背景和项目判断已保留为背景与项目登记，但没有把未经复核的外部数字写成既定事实。
- 第 6 轮初版周计划已明确被第 7 轮连续执行模型取代；具体 L1–L3 任务被保留并吸收到 v2.0 Batch 结构。
- 第 7–13 轮中关于检查点、故障恢复、反馈路由、单任务下发、三层架构、脚本不可变性、非 SaaS 形态与项目复用机制均已进入可执行规划。
- “无遗漏”在本文件中的含义是：13 轮可见对话中的规划要求均有承接位置；不是对第三方事实、论文数据或项目许可证完成了一手认证。