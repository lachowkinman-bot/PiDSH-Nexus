# PiDSH Nexus 迭代留痕 · 2026-12-16

> 本文件是 2026-12-16 的清理与验证收口记录。机器可读汇总见 `reports/4.0/closeout-2026-12-16.json`，过程记录见仓库根 `progress.md`。

## 1. 仓库基线与历史纪律

- 远端仓库：`https://github.com/lachowkinman-bot/PiDSH-Nexus`。
- 回填基线：`master` 的 `d9b3349e8b7a5265341a8eba839a0f30a89362db`（2026-10-11，1551 个已跟踪文件）。
- 保留远端已有 `LICENSE`、`NOTICE`、`THIRD-PARTY-NOTICES.md`、历史 release 文档、标签及全部旧提交。
- 使用**追加回填**方式提交本地 2026-10-11 之后的迭代；不 force push、不重写历史。

## 2. 清理与留存边界

移入临时隔离区并在全部门禁通过后删除的 138 项主要包括：

- 7 个旧安装器、4 个旧 `4.0.0-dev6` 发布 tar、旧 `.dsh-home.pre-*` 回滚副本；
- `.work/` 诊断脚本、夹具、旧 QA 目录和缓存；
- `src-tauri/target`、`.dsh-file-drop`、`docs/.mimosa`、`reports/.tmp`；
- 重复的 v3.0 规划副本及 0 字节垃圾文件。

保留的当前运行必需内容：

- `offline-3.0/runtime-web.zip`、`offline/node`、`node_modules`；
- `installer-output/UniversalWorkbench-Setup.exe`；
- `packs/support-source-pack/support-source-pack.7z`；
- 当前 `.dsh-home`、`workspace`、`deliverables`、用户数据和本地 `config/model-provider.json`。

不进入 GitHub：凭据、`.env*`、`.dsh-home*`、原始日志/截图、临时 QA 数据、大安装器/发布归档、`inputs` 原始资料和 support 归档。

## 3. 本轮修复

| 编号 | 位置 | 修复 |
|---|---|---|
| F-01 | `workbench-ui-plugin/lib/client-v4.js` | 携带请求体时选择 POST、无请求体保持 GET，修复收藏/启用等 `custom/state` 写入被误发为 GET。 |
| F-02 | `workbench-ui-plugin/lib/index.js` | `custom/notes` 路由把裸工作台 ID 规范化为 `pids:<domain>`，保留严格状态校验，修复“保存笔记：notes 非法”。 |
| F-03 | `scripts/4.0-smoke-runtime.ps1` | profile 引擎直接以隐藏 Node 进程启动，避免 `cmd.exe /c` 引号解析失败；旧 `cmd` 仅作回退。 |
| F-04 | `scripts/verify-app.mjs` | 支持从带 token 的入口获取 DSH 0.3 会话 Cookie；无 Cookie 时保留 DSH 0.2 的 `?token=` 兼容路径。 |
| F-05 | `scripts/verify-workbench-ui-v4.mjs` | 兼容 DSH 0.3 预览说明弹窗，精确点击可见“继续”按钮。 |

两项插件修复已同步到本机安装态 `Programs/UniversalWorkbench/workbench-ui-plugin/lib`，并与工作区修复文件 SHA-256 一致。

## 4. 验证结果

### 工作区离线运行时 · DSH 0.2.0-rc.2 / Cordis 4.0.4

- 隔离 QA 初始化：`ok=true`，加载 56 个 bundle。
- `4.0:verify`：32/32；`APP_VERIFY`：45/45；`WORKBENCH_UI_V4`：43/43。
- 壳层严格验证：109/109（11 模块、781 控件、unknown=0）；壳层写 Action：15/15；跨域交付 UI：23/23。
- 运行能力矩阵：FAIL=0（local=145、blocked=20、n/a=8）。
- 工作流契约：549/549；工作流交付：546/546；交付矩阵：117/117（91 个产物）；平台验证：19/19（78 条工作流）；设计验证：21/21；自定义夹具：10/10。
- 运行态冒烟：`app-page` HTTP 200，446688 字节。

### 安装态版本隔离 QA · DSH 0.3.0-rc.2 / Cordis 4.2.0 / Node 26.15.0

- 隔离 QA profile 启动并认证访问成功。
- `WORKBENCH_UI_V4`：43/43（包含 13 域工作台、审批/交付、市场收藏与安装、三步向导、工作台模式、笔记保存、断连恢复、响应式）。
- `APP_VERIFY`：45/45（13 域数据、14 个 Action、勾稽、引擎审计、交付中心、md+pdf 生成、PDF 下载、交付列表）。
- 未触碰真实用户会话、业务数据或真实 profile 状态；仅使用临时 QA 数据根。

## 5. 留痕结论与后续

- GitHub 保存：源码、配置模板、规划/ADR/发布说明、许可与第三方声明、精简验收证据及本迭代台账。
- 本地保留：一份当前源码、一份当前运行环境和用户数据；不保留重复旧备份。大归档和不可替代原件仍需外部离线/加密备份。
- 后续事项：
  1. 独立 DSH 插件自包含打包与安装验收仍是下一开发阶段。
  2. `app.html` 构建仍嵌入 `generated_at`，PRD-01 要求的逐字节可复现构建需要后续修复。
  3. 远端既有历史日志中存在形似 token URL 的字符串，应另行决定历史脱敏/令牌轮换方案；本轮未新增或复制此类日志。
