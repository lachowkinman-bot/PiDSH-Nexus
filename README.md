# PiDSH Nexus 4.0（Universal Workbench）

Windows 10 22H2 / Windows 11 x64 单机交付型工作台与代理环境：**Tauri 桌面壳 + DeepSeek Harness（DSH）+ `workbench-ui-plugin` + 业务域模型、场景、工作流与本地 Action 验收**。

本仓库是项目**源码、契约、脚本、文档与验收证据**的入口，不是完整离线运行包。完整离线运行时、安装器和大体积 support 源材料不进入 Git；复现前请先阅读下方的「仓库包含与不包含」。

> 当前状态：`4.0.0-dev11` 是本机验收候选，不等于 preview/stable。Windows clean VM、外部模型/登录和用户质量确认仍未完成；状态以 [`CURRENT-RELEASE.md`](CURRENT-RELEASE.md)、[`docs/4.0/STATUS.md`](docs/4.0/STATUS.md) 和交付包内的 `reports/4.0/` 为准。

## 1. 项目边界

- **项目性质**：Windows 单机交付型应用与代理环境，离线优先、程序与用户数据分离；不是在线服务模板、npm 库或纯前端 Demo。
- **桌面壳**：`src/` 与 `src-tauri/`，生成 `UniversalWorkbench.exe`，默认以应用窗口而非浏览器标签打开。
- **运行时**：DSH（DeepSeek Harness）profile、Cordis 插件栈，以及 `workbench-ui-plugin/` 工作台 UI 插件。
- **业务层**：13 个内置业务域、14 个随包场景、78 条索引工作流（具体以 `manifests/` 和运行时 API 为准），包含审批、交付物、审计、数据台账与本地 Action。
- **四层包**：`runtime-pack`（运行）、`source-pack`（源码/开发）、`agent-pack`（最小代理上下文）、`support-source-pack`（可选 support 源材料，默认不安装）。
- **外部能力**：真实模型、Lark/IM 登录、付费图片生成、`agy` CLI 等依赖用户自备凭据或外部程序，不属于离线基线。

## 2. 仓库包含与不包含

GitHub 仓库只跟踪适合版本管理的文件：

| 内容 | GitHub 仓库 | 完整离线交付包 |
|---|---|---|
| 源码、`src-tauri/`、`workbench-ui-plugin/` | 是 | 是 |
| `manifests/`、`config/` 示例、`templates/`、`scripts/`、`docs/`、`samples/` | 是 | 是 |
| `agent-pack/`、`agent-task-pack.md`、`GOAL-PACK-4.0.md` | 是 | 是 |
| `offline/`（便携 Node、引擎、离线 npm 包） | **否（被 .gitignore 排除）** | 是 |
| `offline-3.0/runtime-web.zip` | **否（被 .gitignore 排除）** | 是 |
| `installer-output/UniversalWorkbench-Setup.exe` | **否（被 .gitignore 排除）** | 是 |
| `packs/support-source-pack/support-source-pack.7z` | **否（被 .gitignore 排除）** | 是（完整门禁需要） |
| `node_modules/`、`.dsh-home/`、`.work/`、`deliverables/`、`releases/`、`inputs/` | 否 | 按交付规则提供或运行时生成 |
| `config/model-provider.json` 与任何 API Key、Token、Cookie、会话库、浏览器 profile | **否** | 由目标机用户自行配置，绝不复制 |

因此，**只执行 `git clone` 不能直接离线启动**。如果全量交付包存在，以下检查应全部为 `True`；若为 `False`，说明你只有源码仓库，需要从发布方取得与 4.0 匹配的完整离线交付包或安装包（不要把它当成已经可离线运行的安装目录）：

```powershell
Test-Path .\offline
Test-Path .\offline-3.0\runtime-web.zip
Test-Path .\installer-output\UniversalWorkbench-Setup.exe
Test-Path .\packs\support-source-pack\support-source-pack.7z
```

> 注意：GitHub Releases 上的历史 preview 资产不等同于当前 4.0 完整离线包。若当前 Releases 未提供 4.0 runtime/installer，请使用交付方提供的离线介质；源码仓库中的脚本不会凭空包含被 `.gitignore` 排除的大文件。

## 3. 版本基线（不要混用）

仓库中存在两条需要区分的运行线：

| 运行线 | DSH | Cordis | Node | 依据 |
|---|---:|---:|---:|---|
| 源码 / 离线交付基准 | `0.2.0-rc.2` | `4.0.4` | `24.21.0` | `manifests/runtime-web.package.json`、`offline/node/node-v24.21.0-win-x64`、`CURRENT-RELEASE.md` |
| 本机安装态已验收快照（2026-12-19，不随 Git 分发） | `0.3.0-rc.2` | `4.2.0` | `26.15.0` | 本机安装目录 `.dsh-home/profiles/web` 实测；64 个 profile bundles |

源码包的离线运行时归档与安装态升级候选不是同一个版本。复现时请以你拿到的**完整交付包**及其 BOM/版本说明为准；不要把 `0.3.0-rc.2` 写成源码仓库的默认依赖，也不要把源码的 `0.2.0-rc.2` 当成安装态当前版本。

## 4. 路径一：本机安装态复现与全组件验收（推荐产品/QA 验收）

### 4.1 安装与启动

1. 先正常关闭正在运行的 `UniversalWorkbench.exe`（应用使用单实例锁）。
2. 从**完整交付包**运行安装器，或直接启动已安装程序：
   ```powershell
   & "$env:LOCALAPPDATA\Programs\UniversalWorkbench\UniversalWorkbench.exe"
   ```
3. 程序与数据位置分离：
   - 程序根目录：`%LOCALAPPDATA%\Programs\UniversalWorkbench`
   - DSH profile、日志：`%LOCALAPPDATA%\Programs\UniversalWorkbench\.dsh-home\logs` 与 `.dsh-home\profiles\web`
   - 真实用户工作台数据：`%LOCALAPPDATA%\PiDSH Nexus\workspace`
   - 源码/便携 QA 数据根：由 `UNIVERSAL_WORKBENCH_DATA_ROOT` 指定，默认 `%LOCALAPPDATA%\UniversalWorkbench\4.0`
4. 默认后端只监听回环地址 `127.0.0.1:3080`（端口范围 `3080-3180`，跳过第三方插件常用的 `3081/3082`）；`dsh-pocket` 代理使用 `3081` 或其后的空闲端口。若被占用，以启动日志中的实际端口为准。

### 4.2 首次打开界面的两个正常现象

- `dsh-boot-suite` 启动动画可能显示在首页：点击右上角 `SKIP ▸` 或按 `Esc` 可跳过，不是故障。
- 安装态默认先显示 **DS Bot** 团队界面。若要使用 DSH 原始主壳和 `⟡ 工作台`，打开左下角账户菜单（`aria-label="账户"`）→ **经典 Agent 模式**。此时侧栏出现 `插件/Agent 中心/专家/自动化任务/IM机器人/画廊/上下文洞察/任务看板/文渊阁/公司/技能中心/记忆系统/⟡ 工作台/更多` 等入口。

### 4.3 DSH 0.3 的认证规则

DSH `0.3.0-rc.2` 为每个启动进程生成独立 token，未认证访问 `/workbench/api/runtime-status` 返回 **401 是正常健康状态**，不是服务故障。带 token 的入口 URL 会写入：

```text
%LOCALAPPDATA%\Programs\UniversalWorkbench\.dsh-home\logs\tauri-web.log
```

token 只应在当前本机会话中使用；不要贴到 Issue、README、提交记录或终端共享日志中。下面的验收脚本会用该 URL 换取浏览器 Cookie；不要手工把 token 写进命令历史。

### 4.4 在隔离 QA 工作区运行写 Action 验收

写 Action（任务看板 CRUD、技能 CRUD、工作台状态写入等）必须在隔离工作区进行，不能直接指向真实的 `PiDSH Nexus\workspace`。先正常关闭应用，再以独立工作区启动：

```powershell
$qa = Join-Path $env:LOCALAPPDATA 'PiDSH Nexus\qa-repro-workspace'
New-Item -ItemType Directory -Force -Path $qa | Out-Null
$env:UNIVERSAL_WORKBENCH_WORKSPACE = $qa
Start-Process "$env:LOCALAPPDATA\Programs\UniversalWorkbench\UniversalWorkbench.exe"
Remove-Item Env:UNIVERSAL_WORKBENCH_WORKSPACE -ErrorAction SilentlyContinue
```

等待应用启动完成，然后在同一个项目根目录执行只读与写 Action 验收：

```powershell
$log = Join-Path $env:LOCALAPPDATA 'Programs\UniversalWorkbench\.dsh-home\logs\tauri-web.log'
$line = Select-String -LiteralPath $log -Pattern 'dsh web: http://127\.0\.0\.1:\d+/\?token=' | Select-Object -Last 1
if (-not $line) { throw '等待 DSH 写入本次 token URL 后重试；不要共享 token' }
$url = [regex]::Match($line.Line, 'http://127\.0\.0\.1:\d+/\?token=\S+').Value
$env:WORKBENCH_URL = $url
$env:PIDSH_VERIFY_URL = $url

# 如 PATH 没有 Node，可使用安装目录的便携 Node；目录名按实际安装版本调整
$node = Join-Path $env:LOCALAPPDATA 'Programs\UniversalWorkbench\offline\node\node-v26.15.0-win-x64\node.exe'

# 1) API、13 域、勾稽、交付与审计（45 项）
& $node .\scripts\verify-app.mjs --out .\reports\4.0\app-qa.json

# 2) 真实 Chromium UI 旅程；在干净 QA 工作区会自动安装随包样例工作台
& $node .\scripts\verify-workbench-ui-v4.mjs

# 3) 11 个侧栏模块、只读 Action、控件/未注册控件检查
& $node .\scripts\verify-shell-modules.mjs --strict --exercise-reads --out .\reports\shell-audit\qa.json

# 4) 真实写 Action：任务看板、技能中心、用量导出；脚本自行清理测试记录
& $node .\scripts\verify-shell-writes.mjs
```

**顺序要求**：在一个全新的 QA 工作区中，先运行 `verify-workbench-ui-v4.mjs`（它会通过 API 安装样例工作台），再运行 `verify-shell-modules.mjs --strict`；否则 `workbench.local-entry` 可能因样例未安装而失败。`verify-shell-writes.mjs` 仅应在隔离 QA 工作区运行。

**通过标准**：以脚本返回码 `0` 和生成的 JSON 中 `pass: true`、`local_failed: 0`、`unknown_controls: 0` 为准。下列是 2026-12-19 本机安装态快照，数字会随清单和插件增加而变化，不应写死为永久常量：

| 验收脚本 | 本次已测结果 |
|---|---:|
| `verify-app.mjs` | `45/45 PASS` |
| `verify-workbench-ui-v4.mjs` | `43/43 PASS` |
| `verify-shell-modules.mjs --strict --exercise-reads` | `105/105 PASS`，11 模块，1297 控件，`unknown_controls=0` |
| `verify-shell-writes.mjs` | `16/16 PASS` |

安装态验收不要在源码基线的 DSH `0.2` 上照搬 `4.0-smoke-runtime.ps1` 的无认证 `app-page=200` 断言：DSH `0.3` 未认证返回 `401` 是预期行为；应使用带 token URL 的 `verify-app.mjs` 和浏览器验收脚本。验收报告、截图与临时 QA 工作区不得包含真实凭据；提交前清理或仅保留脱敏汇总。

## 5. 路径二：完整交付目录的离线源码复现

此路径要求拿到**完整交付目录**（即本仓库源码 + 被 Git 忽略的运行资产），而不是裸 GitHub clone。目标机无需管理员权限，也不需要全局安装 Node、pnpm、Git、Rust 或 Inno Setup 即可完成离线初始化与运行验证；修改源码、重建桌面壳和安装器则需要对应的开发工具链。

### 5.1 初始化与离线门禁

```powershell
$qa = Join-Path $env:LOCALAPPDATA 'UniversalWorkbench\4.0-qa'
powershell -ExecutionPolicy Bypass -File .\scripts\4.0-init.ps1 -DataRoot $qa
powershell -ExecutionPolicy Bypass -File .\scripts\4.0-verify.ps1 -DataRoot $qa -SkipRuntimeInstall -RuntimeSmoke
```

说明：

- `4.0-init.ps1` 会调用 `scripts\workbench.ps1 -Cmd install`，从完整交付包的 `offline-3.0\runtime-web.zip` 恢复隔离的 DSH profile，并把 `workbench-ui-plugin` 链入 profile；数据根必须位于源码目录之外（脚本会拒绝源码内数据根）。
- `-RuntimeSmoke` 会启动隔离运行时的 DSH 服务（端口 3098）并检查 `app-page`；请先确保 3098 没有被占用。
- 关键证据文件：`reports\4.0\init.json`、`runtime-offline.json`、`runtime-ui.json`、`verify.json`。离线基线应得到 `ok=true`；`4.0-verify` 的完整门禁还要求 `packs\support-source-pack\support-source-pack.7z` 存在，缺失会如实报 FAIL，不应删掉该检查或假装通过。

### 5.2 可选：模型能力探测与在线门禁

离线基线不需要模型配置；要验证目标机自选模型，先复制并编辑示例文件，再通过环境变量注入密钥：

```powershell
Copy-Item .\config\model-provider.example.json .\config\model-provider.json
# 编辑 provider / model / baseUrl / protocol / capabilities；保持 apiKeyEnv 指向环境变量名
$env:WORKBENCH_MODEL_API_KEY = '<user-supplied-key>'
$node = .\offline\node\node-v24.21.0-win-x64\node.exe
& $node .\tools\model-adapter\cli.mjs --probe
powershell -ExecutionPolicy Bypass -File .\scripts\4.0-verify.ps1 -DataRoot $qa -SkipRuntimeInstall -RequireOnline -LiveWorkflow
```

`config/model-provider.json` 已被 `.gitignore` 排除；API Key 只应来自环境变量或 Windows 凭据管理器，不能写入配置文件、README、聊天记录或提交历史。`-RequireOnline` 与 `-LiveWorkflow` 只验证外部模型路径，不应作为离线基线启动的前置条件。

### 5.3 开发、重建与发布

- 源码修改后先重新运行相关验收脚本；涉及发布包时使用 `scripts/4.0-pack.ps1` 等打包脚本，并重新生成 BOM/SHA256 与第三方声明。
- `manifests/runtime-web.package.json` 与 `manifests/runtime-bundles.json` 记录锁定版本；不要用未登记的新版本覆盖离线运行时。
- 当前仓库验证的是**本机候选基线**，不等于 Windows 10/11 clean VM 完整矩阵、跨机重建和用户质量验收已通过。发布前请按 [`docs/4.0/CLEAN-VM-RUNBOOK.md`](docs/4.0/CLEAN-VM-RUNBOOK.md) 执行，并遵守 [`docs/4.0/RELEASE-CHECKLIST.md`](docs/4.0/RELEASE-CHECKLIST.md)。

## 6. 当前已知边界

- **通知模块**：`dsh-notifier@0.13.1` 的兼容声明只覆盖 DSH `0.1.7-*`，与当前安装态 DSH `0.3.0-rc.2` 不兼容，已在 0.3 基线中按策略不安装，验收清单将其标记为可选不可用项；不要把它当作本地 Action 失败，也不要在 0.3 上强行越过预检。
- **外部能力**：真实模型供应商、Lark/飞书/IM 登录、付费生图 provider 需要用户自己的凭据；`agy-staff` 需要本机安装 `agy` CLI，当前无该 CLI。上述能力的 UI 入口/插件加载与工具注册可以验证，但没有真实凭据时不宣称外部调用成功。
- **版本提示**：`billion-context@0.1.219` 对 DSH `0.3.0-rc.2` 会记录“高于其测试上限 `0.2.0-rc.2`”的非阻断警告；`[whale-balance]` 等插件提示也可能记录宿主信任栅栏回退提示。它们不影响离线初始化和本地 Action，但在升级前应复核。
- **clean VM 与发布状态**：Windows 10/11 clean VM、目标机开发重建、跨机升级/回滚和用户质量确认尚未全部完成；因此当前不能宣称 4.0 已达到 stable，release 结论以 `reports/4.0/` 与 `docs/4.0/STATUS.md` 为准。
- **第三方许可**：根目录 [`LICENSE`](LICENSE)、[`NOTICE`](NOTICE)、[`THIRD-PARTY-NOTICES.md`](THIRD-PARTY-NOTICES.md)、[`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md) 以及 support 归档内部声明必须一并保留；第三方插件/依赖许可不统一，再分发或商用前请逐项核对。

## 7. 安全

- 不提交、不复制、不输出真实 `.env`、API Key、OAuth Token、Cookie、会话库、浏览器 profile、`config/model-provider.json` 或未脱敏业务数据。
- 验收写入仅使用隔离 QA 数据根或独立 `UNIVERSAL_WORKBENCH_WORKSPACE`；完成验收后确认真实工作区没有 QA 收藏、测试审批人、测试任务或测试技能残留。
- 安装第三方插件、登录个人机器人/IM 账号或连接远程服务前，确认来源、许可证、权限和数据处理边界；不要使用来源不明的插件包。
- DSH Web 默认只绑定 `127.0.0.1`；如需修改监听地址或开放局域网访问，必须自行增加认证和访问控制。