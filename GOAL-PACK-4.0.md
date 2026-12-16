# Universal Workbench 4.0 Goal Pack

> 状态：固化于 2026-10-02  
> 目标平台：Windows 10/11 x64  
> 原始方案：`F:\AI_HR_Workshop\HR_AI线下实战集训营\工作台pi-dsh方案`  
> 3.0 基线：`F:\Pi_DSH_workplace\universal-workbench-3.0`

## 1. 总目标

在全新 Windows 10/11 x64 环境中，从 4.0 方案目录完成初始化、运行、产出和继续开发。资源包必须支持 User 选择的预览或稳定发布，但不能绕过硬门禁。

“可跨机复用”的验收含义：

1. 目标机不依赖开发机的全局 Node、pnpm、Rust、浏览器 profile 或项目缓存。
2. 目标机能从 4.0 目录建立隔离的数据根和 DSH profile。
3. 运行包在断网条件下完成安装、启动、13 域导航和本地交互。
4. 用户选择模型后，至少一条真实工作流完成模型调用、审计和交付物落盘。
5. 开发者可以在目标机修改源码、运行验证、重建安装包并重新打包。
6. 可选插件按用户需求从 `support-source-pack` 选择安装，不默认全量安装。
7. 升级和回滚保留用户数据，可在 clean VM 中重复验证。
8. 所有门禁输出机器可读证据，缺少字段即失败。

## 2. 四层资源边界

| 层 | 目录 | 内容 | 目标机语义 |
|---|---|---|---|
| runtime-pack | `packs/runtime-pack/` + 根级 `offline*`、`installer-output/` | 安装器、runtime、便携 Node、离线包 | 运行产品，严格离线 |
| source-pack | 项目根目录（排除 packs、运行数据和大体积缓存） | 源码、脚本、测试、manifest、模板 | 继续开发、验证、重建 |
| agent-pack | `packs/agent-pack/` + `agent-pack/` 模板 | 最小 agent 配置、任务包、技能说明 | 让 Codex 等 agent 加载并恢复工作流 |
| support-source-pack | `packs/support-source-pack/support-source-pack.7z` | 全量可选插件源材料 | 按需选择、离线提取，不默认全量启用 |

`support-source-pack` 是压缩资源库，不是默认 runtime。选择结果写入 `selection.lock`，只提取被选中的插件。

## 3. 输入与版本

- 原始方案顶层文档固化到 `inputs/original-scheme/`。
- 3.0 源码和证据固化在当前根目录，旧版索引保留在根级只读文件中。
- 原始包、3.0 包、support 源材料均必须列出文件清单、来源和 SHA256。
- 4.0 使用 `semver + buildId`；内容变化必须生成新 `buildId`。
- 发布目录不可变：`releases/4.0.x/`；`latest` 仅作指针。

## 4. 阶段一：基础架构对比与冻结

输入：

- `docs/retro/RETRO-PRD.md`
- `docs/retro/adr/`
- `progress.md`（3.0 历史记录）
- `reports/`
- `manifests/`
- `inputs/original-scheme/`

工作：

1. 为每个基础架构模块记录职责、3.0 实现、4.0 决策、依赖、风险、验证方式和证据路径。
2. 未找到的决策必须标记 `UNKNOWN`，不得猜测。
3. 锁定接口、数据目录、插件边界、模型适配边界和发布标识。
4. 识别已否决方案和不能跨机复用的假设。

产出：

- `SESSION_INDEX.md`
- `docs/4.0/STAGE1_ARCH_REPORT.md`
- `manifests/input-bom.json`

阻断条件：

- 存在未登记的开发机绝对路径依赖。
- 任一核心模块缺少职责、边界、验证方式或证据。
- 将原始 ZCode SQLite 明文凭据或真实业务数据放入资源包。

## 5. 阶段二：功能、插件和模型适配补全

工作：

1. 对纳入 4.0 的模块给出实现方式、理由、依赖、验收和资源需求。
2. 生成 `manifests/plugin-catalog.json` 与选择 profile。
3. 模型由目标机用户决定，不绑定 `deepseek-flash`。
4. 提供 OpenAI-compatible、DSH native 和离线 adapter 配置路径。
5. 能力分为 `L0` 文本、`L1` usage/结构化输出、`L2` 工具和受控文件读写。
6. 能力不足只阻断依赖该能力的功能。

产出：

- `docs/4.0/STAGE2_FEATURE_REPORT.md`
- `manifests/plugin-catalog.json`
- `manifests/model-provider-contract.json`
- `config/model-provider.example.json`

阻断条件：

- 插件选择没有依赖、peer、许可证和冲突检查。
- 模型配置要求写死某个供应商或把密钥写入文件。
- 需要 `L2` 的执行路径被 `L0` 文本输出冒充。

## 6. 阶段三：打包和恢复材料

工作：

1. 生成 `AGENTS.md`、`agent-task-pack.md`、`RESOURCE_CHECKLIST.md`。
2. 生成四层包清单和 SHA256。
3. 打包前执行白名单、秘密扫描和 PII 扫描。
4. 生成 SBOM 和第三方许可证清单。
5. 生成 `releases/4.0.x/BOM.json` 与恢复脚本。

产出：

- `agent-task-pack.md`
- `RESOURCE_CHECKLIST.md`
- `releases/4.0.x/`
- `packs/support-source-pack/selection.example.json`

阻断条件：

- 任何凭据、会话库、浏览器 profile、缓存或未登记用户数据进入发布包。
- 任何不可再分发内容未经许可说明直接进入发布包。
- 发布包不能在一台机器上独立计算和校验自身清单。

## 7. 阶段四：clean VM 运行复现

环境：

- Windows 11 x64 clean VM：完整运行门禁。
- Windows 10 22H2 x64 clean VM：preview 做冒烟，stable 做完整门禁。
- 普通用户、无开发工具、无旧凭据、无项目缓存。
- 安装和启动阶段断网。

运行门禁：

1. 校验包 SHA256。
2. 安装 runtime，非管理员用户完成。
3. 启动后打开主驾驶舱和 13 域导航。
4. 完成至少一条本地交互和落盘。
5. 执行 30 分钟的稳定性检查，记录加载、pending、crash 和端口状态。

在线模型门禁：

1. 用户配置 provider、model、baseUrl 和 `apiKeyEnv`。
2. 运行能力探测，生成 `reports/4.0/model-capability.json`。
3. 至少一条工作流真实调用模型，返回正文、模型标识和 usage。
4. 审计包含 `engine.run`，交付物真实落盘。
5. 失败只阻断在线功能，不破坏离线基线。

## 8. 阶段五：clean VM 开发复现

工作：

1. 恢复 source-pack 和 agent-pack。
2. 使用锁定版本和 URL 恢复开发工具链。
3. 修改一个最小功能，运行相关测试。
4. 重建 app、runtime 和安装包。
5. 重新生成 BOM、SHA256 和发布报告。

通过条件：

- 修改后源码、构建脚本和资源清单一致。
- 构建过程中不要求开发机缓存。
- 新构建产物可以在同一 VM 的第二个干净用户或回滚快照中安装。

## 9. 升级与回滚门禁

1. 安装旧版本。
2. 生成用户数据、审计和交付物。
3. 安装新版本到独立版本目录。
4. 运行自检后切换 `current` 指针。
5. 验证用户数据保留、插件选择保留、旧版本可回滚。
6. 注入失败条件，验证切换失败不会破坏当前版本。

## 10. 发布规则

- 硬门禁失败：preview 和 stable 都禁止发布。
- 硬门禁通过、存在已登记非阻断缺口：允许用户决定 preview。
- stable 需要 Windows 10/11 双系统完整门禁和用户质量确认。
- 证据格式必须是 JSON；缺失字段、时间、命令、退出码或产物哈希时判 FAIL。

## 11. 模型与凭据规则

- `config/model-provider.json` 只保存 provider、model、baseUrl、协议和 `apiKeyEnv`。
- API Key 只从环境变量或 Windows 凭据管理器读取。
- 不在命令行、日志、审计或报告中打印密钥。
- 资源包不包含真实密钥、OAuth token、会话历史或浏览器凭据。
