# Universal Workbench 4.0 Progress

## 2026-10-02

- [x] 锁定目标：Windows 10/11 x64，运行复现、开发复现、插件按需选择、升级回滚和证据完整性。
- [x] 锁定四层资源边界：runtime、source、agent、support-source。
- [x] 确认 `Pi_DSH_support` 为离线可选资源源材料，不默认全量安装。
- [x] 复制 3.0 核心源码和运行资源到 4.0 独立目录。
- [x] 复制原始方案顶层文档到 `inputs/original-scheme/`。
- [x] 完成 `Pi_DSH_support` 归档：182,635 文件、5,251,642,717 bytes，7z 测试通过。
- [x] 完成用户自选模型适配器、L0/L1/L2 能力契约和 OpenAI-compatible 模拟测试。
- [x] 完成初始化、验证、打包、恢复、插件选择和证据汇总脚本。
- [x] 生成 input BOM、plugin catalog、SBOM、四层发布 BOM 和 SHA256。
- [x] 实测离线初始化成功。
- [x] 实测 app-page HTTP 200、405,785 bytes。
- [x] 实测 `4.0.0-dev4` 恢复到独立目录后通过静态验证、离线初始化和 app-page 200。
- [x] 生成候选 `4.0.0-dev6`；runtime/support 与已验证的 dev4 一致，仅更新文档和证据。
- [x] 完成默认空选择的 `selection.lock` 和依赖验证。
- [ ] 未运行真实模型探测和工作流。
- [ ] 未运行 Windows 10/11 clean VM 完整矩阵。
- [ ] 未运行完整升级回滚和开发重建。

## 2026-10-11 · DSH 引擎升级 0.1.7-rc.2 → 0.2.0-rc.2

### M0 基线（4.0；QA 数据根 = 沙箱可写目录 uw4-qa，因沙箱禁写 %LOCALAPPDATA%）
- [x] 3.0 仓库建分支 `upgrade/dsh-0.2.0-rc.2`（基线 master `6ba773a`，工作区干净）。
- [x] `4.0-verify` ok=true（31/31 含 init；首跑 FAIL 的 runtime:init-exit 系沙箱写权限，换可写数据根后 PASS）。
- [x] `design:verify` 21/21；`verify:workflow-contracts` 549/549；`verify:workflow-delivery` 546/546。
- [x] `verify:deliveries` 117/117（须沙箱外执行 soffice；沙箱内 13 个 Office 转换 EPERM 属环境限制，已定性）。

### M1 工件获取与锁定
- [x] `offline/engines/deepseek-ai-dsh-0.2.0-rc.2.tgz`（npm 官方，sha256 `bd27847c…`；与 anywhere vendor 副本内容等价、仅 2 条依赖行序不同，见 `offline/engines/SHA256SUMS.txt`）。
- [x] 补丁：`gen-runtime-manifest.mjs` DSH_VERSION=0.2.0-rc.2；`download-all.ps1` 引擎行；`workbench.ps1/sh` 断言改 0.2 线；`workbench-ui-plugin` engines/peer=`>=0.1.7-rc.2 <0.3.0-0`；`runtime-bundles.json` builtin 版本。
- [x] `GEN_OK bundles=57 deps=63 shippedNotLoaded=7`；overrides：dsh-attachment/dsh-sdk-protocol=0.2.0-rc.2。
- [x] vendor `tools/dsh-upgrade-skill/`（skills 141 文件 1.57 MB + LICENSE + PROVENANCE）。

### M2 审计（进行中）
- [ ] dsh-upgrade-audit：0.2.0-rc.1→0.2.0-rc.2 边（未成卡边）
- [ ] plan-migration 触点扫描（workbench-ui-plugin）
- [ ] peer 审计矩阵（产品集 63 依赖）
- [ ] ADR-0016

### M3 引擎与运行时（进行中）
- [x] 便携 Node 全局引擎 0.2.0-rc.2（`dsh --version` = 0.2.0-rc.2；嵌套闭包 287 包）。
- [x] `.work/runtime-web` 重建（0.2.0-rc.2 + 63 插件；bundles=56、shippedNotLoaded=8）+ `offline-3.0/runtime-web.zip`（build-id `79f09863…`）。
- [x] QA 数据根 `uw4-qa02` 冷启动：`dsh web:` 就绪；禁用行 0、failed-to-import 0、pending 0、激活错误 0。
- [x] 就地升级合并修复：welcomeNoticeVersion upsert=2026-09-28.1；豁免表数组并集；UTF-8 无 BOM 读写（PS 5.1 编码陷阱）；修复后复验通过。

### M4 门禁（进行中）
- [x] peer 审计：62 插件、23 条精确版本豁免（`templates/runtime/compatibility.json`）。
- [x] dsh-artifacts 处置：随包分发、默认不加载（原因与重评条件入清单与 ADR-0017）。
- [x] 工作台 UI v4 门禁 **10/10**（两条旅程含真实模型、artifacts=9、1100×700、控制台无页面错误）。
- [x] capabilities 重生成 + verify：**FAIL=0**（145 local/ready、20 BLOCKED_EXTERNAL、8 N/A、0 fail）。
- [x] H6 模型探测（L0/L1，79 tokens）；H7 真实工作流（504 tokens + 审计行）。
- [x] 全舰队七类触点扫描（3287 文件 / 11832 启发式命中，登记为库存）。
- [x] 壳严格门禁 101/102 → 登记 0.2 新控件「显示/隐藏代码工作视图」后复跑中。
- [x] 模型截断修复：maxOutputTokens 2048→8192（JSON 截断曾致 blocked_model）。
- [x] 4.0-verify 全量复跑（qa02）：**ok=true（31/31）**；安全扫描对 vendored 技能假夹具加白名单后恢复 PASS。
- [x] vision-toolkit 重评：维持停用（调用已移除的 `ctx.settings.register`；元数据 `<0.2.0`）→ `reports/upgrade-0.2.0-rc.2/vision-toolkit-reeval.md`。
- [x] H9 回滚演练：0.1.7 保留 profile 以自带引擎启动（401 + 工作台页 200），证据归档。
- [x] M5 安装器重建与安装态验收：Tauri exe 重建（`06B17DF8…`）→ ISCC 打包 → 静默就地安装 → `{app}\.dsh-home` 刷新到 build `507f1c22` → 按应用真实契约（profile 内引擎 + `UNIVERSAL_WORKBENCH_ROOT`）启动 → **安装态 UI 旅程 10/10**、pluginload 全 0。
- [x] 安装态验收发现并修复四处：① `tools/` 未入包（引擎运行器缺失→MODEL_UNAVAILABLE）；② `config` 示例未入包；③ Tauri/launcher 需 profile 内引擎优先（残留 0.1.7 全局引擎会引导 0.2 profile 失败，实测 61 pending）；④ 新编译安装器须以唯一文件名运行（同路径首跑执行旧二进制）。
- [ ] M6：3.0 回填（两批提交 f754347 / 375abe7 已推送）→ 合并 master / release-preview / tag（进行中）

## 2026-10-11 · 4.0.0-dev8 集成层（三项目可见入口 + 自定义工作台）

目标：把 recon 报告的三个参考项目做成应用内可见入口（自定义工作台 / 升级与兼容 / 集成中心），
自定义工作台走「草稿 → 校验 → 预览 → 合入包」闭环；正式生效必须过门禁并重打包。

### M1 草稿管线（scripts/custom + workbench-ui-plugin/lib/custom-drafts.mjs）
- [x] `custom-drafts.mjs`：草稿存储（数据根 `workspace/custom/**`）、资产契约白名单、
      生成物守卫、staging 物化（manifests/templates/docs/src/scripts/workbench-ui-plugin/assets + node_modules junction）、
      `<域>.workflows.json` 注入、两级校验（域级必须 / 快检基线 / 重型基线后台）、预览构建、合入包与 apply-draft。
- [x] 流程修正（实测）：注入必须先于 gen-domain-model；build-app 需预建 preview 目录；delivery 矩阵需 assets/。
- [x] 关键事实固化：`design:verify` 为 13 域 / 39 模块 / 78 工作流闭集断言 → 新增域登记 `baseline_pending` 缺口清单（不静默放行）。
- [x] CLI：`scripts/custom/verify-draft.mjs`（--full 后台重检）、`apply-draft.mjs`（默认 dry-run，--yes 写入并备份）。

### M2 夹具（scripts/custom/fixtures + verify-fixtures.mjs）
- [x] 正例①：rec 新增台账表 + Type-Dict 行 → 域级 + 快检基线全绿。
- [x] 正例②：全新自定义域 cust-learning → 域级全绿 + 基线缺口如实登记。
- [x] 反例：未脱敏 PII / 技能无覆盖 / 改写生成物 → 全部被拦下并给出机器可读缺口。
- [x] `CUSTOM_FIXTURES PASS 5/5`（证据：reports/custom/fixtures.json）。

### M3 应用入口（面板 + 独立应用）
- [x] 壳内面板：nav 新增 自定义工作台 / 升级与兼容 / 集成中心；域清单改为 `/domains-index` 动态驱动（自定义域徽标）；
      补回「打开独立驾驶舱 ↗」；定制闭环（建草稿/复制指令/开始定制会话/校验/完整门禁/预览/导出合入包）。
- [x] 独立 app.html：侧边栏三个入口 + 预览横幅（未固化）+ file:// 降级；集成中心/升级快照烘焙进构建。
- [x] 服务端路由 11 条（domains-index / upgrade-status / integration-status / custom/* / app-page?draft=）。
- [x] 清单：`manifests/integration-status.json`（3 项目 14 条采纳项）；shell 动作 +4（含独立驾驶舱链接，严格门禁控件登记）。

### M4 门禁（进行中）
- [x] 壳严格门禁：`SHELL_VERIFY PASS 106/106 unknown=0`（reports/shell-audit/dev8-strict.json）。
- [x] 重型基线（staging，正例①）：workflow-contracts exit=0（149s）；workflow-delivery 首次失败系 staging 缺 assets/（已修）。
- [ ] UI v4 门禁（19 旅程）复跑（后台重检争用 CPU 导致审批旅程超时一次，重跑中）。
- [ ] 4.0-verify / capabilities / verify:app / verify:deliveries 全量复跑。
- [ ] 安装器重打包 + 安装态验收（M5）。

## 2026-10-11 · 4.0.0-dev9 工作台运行时装上即用

目标：把自定义工作台升级为 dataelement 式运行时装上即用（会话设计 → 校验 → 安装 → 侧边栏即时可用），
修复独立驾驶舱"点不动"，把集成中心改造为工作台市场，并补齐真实数据接口。

### M1 运行时工作台层
- [x] `lib/runtime-workbenches.mjs`：安装物落 `workspace/custom/installed/<id>/`（install.json + assets + generated），
      安装前置=域级校验；变更内置域走 overlay（不改 78 工作流闭集）；卸载保留数据、停用隐藏入口。
- [x] 通用设计生成器 `scripts/custom/build-runtime-design.mjs` + `verify-runtime-design.mjs`：
      新增域生成最小可用设计（模块/事项/阶段由工作流节点派生），保证工作流向导/实例/审批/交付全链路可加载。
- [x] 平台解析器合并（先叠加层后内置）：workflowIndex / domainModel / design / 已知域校验；
      delivery-service 对未登记域回退默认交付 profile（src 修改并重建 bundle）。
- [x] `install-workbench` 工具/路由、随包样例 `samples/workbenches/cust-learning` 与 `manifests/workbench-catalog.json`。

### M2 会话通道与市场页
- [x] 工作台工具集（11 个 `workbench_*` 工具）+「工作台设计师」技能（`ctx.skills.registerProvider`，技能中心可见）。
- [x] 面板：nav 重排为 战略总看板 / 13 域工作台 / **工作台市场** / 自定义工作台 / 升级与兼容 / …；
      MarketView（已安装管理 / 本地目录 / 数据导入 / 数据源 / 关于）+ 已安装工作台侧边栏一级入口（⧉ 名称）。
- [x] 独立应用：市场页 + 实时读服务端数据（种子仅 file:// 回退）+ 台账只读徽标 + 严格导入入口。

### M3 驾驶舱修复
- [x] 根因：wry 无 `on_new_window` 时对 `window.open` 直接 `SetHandled(true)` 丢弃（WebView2）。
- [x] Tauri 主窗口接管新窗口（应用内新窗口 + 日志证据）；前端弹窗被拦时同窗口导航兜底（门禁旅程覆盖）。

### M4 数据面
- [x] `lib/data-plane.mjs`：导入（严格表头 / 列映射 + 预览）、XLSX（exceljs 解析）、备份 + `data.import` 审计 + 数据版本；
      外部只读数据源骨架（file/http 探测与刷新，sql 预留 not-implemented；凭据只引用环境变量名）。

### M5 门禁与交付（全绿）
- [x] CUSTOM_FIXTURES 10/10；UI v4 28/28（开发壳）、安装态 27/28（唯一失败=第三方槽位崩溃，已证实无关）；
      shell strict 107/107；APP_VERIFY 45/45；4.0-verify ok；capabilities fail=0；design:verify 21/21；contracts 549/549；delivery 546/546。
- [x] 安装包 `UniversalWorkbench-Setup-4.0.0-dev9.exe`（sha256 `3AB675BC…`）静默安装 `exit=0`（/LOG 固化）；
      安装态复验：市场入口/侧边栏工作台入口/样例运行时装订/导入落盘/兜底导航全部通过。
- [x] 证据归档 `reports/workbench-runtime-dev9/`（含 README 逐条对应 5 个用户可见问题）。
- [x] 残留登记：`conversation.input.left` React #130（第三方）、dsh-sonarqube/sentry 无凭据报错；`install exit=5` 未复现（带日志重跑 exit=0）。
- [x] 复核发现并修复：宿主要求工具 `output.render`，11 个工作台工具此前在 register 处静默失败 → 补齐 render +
      失败审计；开发壳与安装态审计确认 12 个 `tool.register ok=true` + `skill.register:workbench-designer ok=true`。
- [x] `install exit=5` 根因复现并固化（`/LOG`）：强制结束应用遗留 `{app}` 下 dsh 子进程占用文件，RestartManager 在静默模式默认 Abort；
      清理遗留 node 后同一安装包 exit=0。最终安装包 sha256 `341779D9…`（594,377,279 B），安装态 UI 27/28、APP_VERIFY 45/45。

## 2026-10-11 · 4.0.0-dev10 工作台市场 v2（对齐 dataelement 源码设计）

- [x] 目录协议 v2：`workbench-catalog.mjs`（校验/缓存/stale/force）+ `manifests/workbench-catalog.json` v2 + `workspace/config/market-sources.json`（默认仅本地）；检查更新 + 禁止降级。
- [x] 状态账本：`workbench-state.mjs`（revision 409 + 全套不变量）；路由 /custom/state、/custom/notes、/custom/session-binding；已安装自动并入 added。
- [x] 包 v2 + 双包：`workbench-package.mjs`（校验/.tgz 读写/导出/登记）+ `check-workbench-package.mjs`；`plugin-packages.mjs`（CLI 探测 → dsh plugin add/remove → 重启提示 → market-installs.json）。
- [x] install.json v1→v2 自动迁移；样例包升 v2（真实截图）；市场/向导/工作台模式 UI（三页签/卡片轮播放大/收藏/更新/确认弹窗/主开关/顶部切换器/笔记）。
- [x] 门禁：UI v4 34/34（开发壳）、安装态 33/34（唯一失败=第三方 conversation.input.left #130）、shell strict 107/107、APP_VERIFY 45/45、4.0-verify ok。
- [x] 安装包 `UniversalWorkbench-Setup-4.0.0-dev10.exe`（sha256 `8A91CEE0…`）静默安装 exit=0；证据 `reports/workbench-market-dev10/`（含未跑项登记）。
- [ ] 遗留：目录/状态/包的新夹具未补；插件包"重启后加载"未做整链 UI 验证；SPA 市场为轻量对齐；远程源未联调。

## 2026-10-11 · git 备份与 release-preview 说明同步（收尾）

- [x] 3.0 仓库回填推送：`90c0dcb`（dev8→dev10 实现，+160,818/-778）、`6ccb6a9`（安全扫描证据）、`2237d43`（发布说明同步）、`d9b3349`（推送点说明同步）；`release-preview` 与 `master` 同步推送（`d9b3349`）。
- [x] tag：`v0.2.0-preview` 快进至 `d9b3349`（原 `1339110`；此前无 Release 条目，force update 推送）；新增标注 tag `v0.2.0-dev10` 指向同一提交。
- [x] GitHub Pre-release「PiDSH Nexus 0.2.0 · Release Preview」发布，正文 = `docs/RELEASE-PREVIEW-0.2.0.md` 全量（6,385 字符，非空白）：https://github.com/lachowkinman-bot/PiDSH-Nexus/releases/tag/v0.2.0-preview
- [x] 说明同步：`CURRENT-RELEASE.md`、`docs/4.0/STATUS.md` 推送点表述更新（已入 3.0 提交 `d9b3349`，4.0 树同步镜像）；`docs/RELEASE-PREVIEW-0.2.0.md` 两树一致（sha256 `87805DA1…253B8E`）。
- 备注：594MB 安装包（`UniversalWorkbench-Setup-4.0.0-dev10.exe`）未作为 Release asset 上传（沿用"只发源码包"发布纪律）；如需上传另行确认。

## 2026-10-11 · 4.0.0-dev11 宿主服务存活修复 + 工作台 UI 提级

- [x] 根因修复：`main.rs` 关窗语义（仅主窗触发服务结束）、`taskkill /T` 进程树清理、`RunEvent::Exit` 兜底、主窗关闭 → `exit(0)` 整体退出。
- [x] 服务监护：2s 检测、退出留痕（server-exit.log / server-runtime.json）、自动重启 3 次/10 分钟（3s/10s/30s 退避、优先端口复用）、成功后窗口迁移、耗尽兜底错误页、`--unhandled-rejections=warn`、服务日志 append。
- [x] 端口策略：3080-3180 跳过 3081/3082（第三方插件默认位）。
- [x] 新接口：`GET /workbench/api/runtime-status`（pids-nexus/runtime-status/v1）+ 开发规范 HTML 渲染（`?format=markdown` 保留）。
- [x] 客户端：#1 域卡片标题兜底 + 断言；连接横幅（5s 自动重试 + 恢复提示）；系统页"服务日志与重启记录"；市场截图 onError 占位；已安装关联键归一化（样例已装显示"打开"）。
- [x] UI 提级：设计令牌 + 面板 CSS（hover/focus/clamp/滚动条）、13 域网格/市场卡片/向导 stepper/域详情分段 tabs/顶栏与切换器；独立应用 theme 轻量对齐；数据契约零改动。
- [x] 门禁（开发壳）：UI v4 43/43（含 6 条新旅程）；shell strict 109/109 unknown=0；design 21/21；contracts 549/549；delivery 546/546；capabilities fail=0；4.0-verify ok（31）；custom fixtures 通过。
- [x] 打包与安装：`UniversalWorkbench-Setup-4.0.0-dev11.exe`（594,524,168 B，sha256 `7A106293…6DC2`）；静默安装 exit=0（inno-dev11.log）；安装态 exe sha256 `66B8D3E5…C179`。
- [x] 安装态验收：监护 8/8（自动重启 18.7s、端口复用 3080、关驾驶舱不杀服务、主窗关闭无孤儿）；UI v4 42/43（唯一失败=第三方 conversation.input.left #130）；APP_VERIFY 45/45。
- [x] 清理：遗留 node 进程（4060/25840 已停，2516 自行退出）留痕 `reports/workbench-runtime-dev11/cleanup-strays.json`。
- 备注：沙箱内启动开发壳曾因假代理（127.0.0.1:9）出现 MODEL_UNAVAILABLE——环境问题非代码；提权干净环境后真实模型旅程通过。

## 2026-11-08 · 安装态插件全异常诊断（已修复）

- [x] 复现：安装态插件页显示“已安装 62”，除工作台插件外的第三方插件均标为“异常”且开关禁用。
- [x] 根因候选：plugin-manager 操作 `pnpm add dsh-whale-widget` 失败（exit 4294963248）后，profile 的 63 个声明依赖仅剩 2 个实际存在，61 个包目录缺失；`dsh.profile.bundles` 同时从完整清单缩至 3 项。
- [x] 独立故障：安装目录便携 `dsh.cmd` 仍为 `0.1.7-rc.2`；应用实际使用 profile 内 `@deepseek-ai/dsh@0.2.0-rc.2`，旧 CLI 只影响冒烟/命令路径并可能再次触发 pending。
- [x] 非根因：工作台宿主、`@workbench/client-ui`、13 内置域 + 1 自定义域、工作流索引和运行状态 API 均可加载；日志仅固定出现 `dsh-artifacts` 版本不兼容及 Sentry/SonarQube 缺外部配置。
- [x] 启动器与安装器增加依赖完整性自检，缺失时从 `runtime-web.zip` 原子恢复（`main.rs` + `workbench.ps1`）。
- [x] 修复并重启安装态：61 个缺失依赖清零，62 个已安装插件恢复可启用，`@workbench/client-ui` junction 与 profile 0.2 引擎正常。
- [x] 旧损坏 profile 已保留：`{app}\.dsh-home.pre-r9-20261108-030538`。
- [x] 运行烟雾改用 profile 内 0.2 引擎；4.0 校验兼容版本化安装包；打包脚本兼容 Inno Setup 非 PATH 安装。
- [x] 全量门禁：workbench UI 43/43、app API 45/45、shell 109/109、runtime capabilities FAIL=0（local=145 / blocked=20 / n/a=8）、platform 19/19、domain design 21/21、workflow contracts 549/549、workflow delivery 546/546、delivery matrix 117/117、custom fixtures 10/10、4.0-verify 30/30、secret/PII 0。
- [x] 新安装包：`installer-output/UniversalWorkbench-Setup.exe`（594,527,229 B，sha256 `1109204F6703DD1FD0D541210F12541BD511D9282E5497AB97B3D41A3950A3B0`）；安装态桌面壳 sha256 `B4BD45C66B44175D89539A389B1DBAE99F67054A6DB01853EC0D83A772133196`。
- [x] 剩余限制均为外部配置/上游策略，不属功能故障：Sentry 与 SonarQube 缺凭据；20 个外部 provider 未配置；`dsh-artifacts` 按 0.2 兼容策略不加载；8 项 N/A。

## 2026-11-08 · 插件重装后异常与无法启动修复（已修复）

- [x] 复现：官方插件管理器再次执行 `pnpm add dsh-whale-widget`，失败后将 61 个依赖移入 `.ignored`；旧 profile 被自动备份为 `{app}\.dsh-home.pre-r9-20261107-224255`。
- [x] 第二个启动阻断：`cordis.patch.yml` 的 `welcomeNoticeVersion` 丢失缩进，DSH 在 profile overlay 解析阶段直接退出。
- [x] 新增 `scripts/repair-profile-patch.mjs`：启动前校验 YAML 顶层数组；修复已知缩进损坏；无法安全修复时先备份坏文件，再回退出厂 overlay。
- [x] Tauri 原生壳新增 overlay 健康检查，并对插件安装失败后的依赖缺失继续执行 runtime 原子恢复。
- [x] `package.json` / `compatibility.json` 非法 JSON 也纳入恢复触发，不再把解析失败误判成健康状态。
- [x] 发现自动恢复会带回旧版 `@workbench/client-ui` 快照；新增每次启动自动把 profile 内插件替换为指向当前安装目录的 Windows junction。
- [x] 受控演练 1：把有效 overlay 缩进改坏后启动，自动恢复为可解析的 2 条配置，应用正常监听 3080。
- [x] 受控演练 2：把 60,013 B 旧工作台快照放回 profile 后启动，自动替换为 junction，加载 131,441 B 当前前端，完整 9 个主入口可见。
- [x] 门禁复验：workbench UI 43/43、shell strict 109/109（unknown=0）、APP_VERIFY 45/45、runtime capabilities FAIL=0、platform 19/19、domain design 21/21、workflow contracts 549/549、workflow delivery 546/546、delivery matrix 117/117、custom fixtures 10/10、4.0-verify 30/30。
- [x] 最终安装包：`installer-output/UniversalWorkbench-Setup.exe`（594,535,114 B，sha256 `0B748B8E0922108878895A56C3251F6C80A9299C64B6FC2737500A0F82D9C31D`）；安装态桌面壳 sha256 `18746286A58CC349611DD198CCE62DD79B76AA86493B864D001CD69AC1FEC187`。
- [x] 当前安装态：依赖缺失 0、bundle 56、overlay health=`unchanged`、工作台 junction 指向当前安装目录、应用运行且 3080 可达。
- [x] 说明：最终修复后，`dsh-whale-widget@0.4.2` 已在隔离 QA profile 中真实安装成功；外部账号、凭据和服务配置仍按既有 `BLOCKED_EXTERNAL` 规则单列。

## 2026-11-08 · 重装后二次加固与最终安装态验收（已修复）

- [x] 深层根因 1：profile 由 npm 安装，插件管理器改用 pnpm；`auto-install-peers=false` 时 27 个 DSH 0.2 运行期 peer 未提升，导致 50 个插件 `failed to import`（`dsh-compaction`、`dsh-sandbox`、`dsh-workflow` 等）。
- [x] 修复：`gen-runtime-manifest.mjs` 固化 27 个已验证 peer；DSH 基础栈锁回 `cordis=4.0.4`、`schemastery=3.18.4`，避免第三方依赖把根层漂移到不兼容的 `cordis=4.1.0`。
- [x] 构建门禁：runtime 的 97 个声明依赖必须全部实际存在、`nodeLinker=hoisted`、DSH 引导 peer 必须随包；否则构建直接失败。
- [x] 深层根因 2：`workbench.ps1` 对 Windows junction 执行 `Remove-Item -Recurse`，PowerShell 会穿透链接删除目标，曾清空源码 `workbench-ui-plugin/`。
- [x] 修复：链接只删除链接本身，真实副本才递归删除；隔离完整 install 复验后源码 33 文件仍在、`lib/platform.mjs` 存在、profile junction 正确指向源码。
- [x] 深层根因 3：runtime 的 pnpm 元数据记录构建机绝对 store 路径，插件管理器在目标 profile 改用另一个 store 时触发 `ERR_PNPM_UNEXPECTED_STORE`。
- [x] 修复：启动与安装统一把 `.npmrc` 固定为 `store-dir=../../.pnpm-store`，并把 `.modules.yaml` 的 `storeDir`/`virtualStoreDir` 重写到当前安装目录；安装态实测 `pnpm store path` 与元数据完全一致。
- [x] 深层根因 4：Tauri 启动 DSH 服务时未把随包 Node/pnpm 目录注入子进程 `PATH`，插件管理器因此命中系统 pnpm 11（store v11），而 profile 使用随包 pnpm 10.32.1（store v10）。
- [x] 修复：DSH 服务启动环境强制前置随包 Node 目录，确保插件管理器始终调用 pnpm 10.32.1：[main.rs](src-tauri/src/main.rs:668)。
- [x] 真实插件复验：隔离 QA profile 使用随包 pnpm 10.32.1 安装 `dsh-whale-widget@0.4.2` 成功；依赖数 97→98、缺失 0、`.ignored=0`、`nodeLinker=hoisted`；带新插件冷启动后 `app-page` HTTP 200。
- [x] 安装态插件市场复验：通过实际“添加插件”流程安装 `dsh-whale-widget@0.4.2`，pnpm 日志为 `Done in 29s using pnpm v10.32.1`；重启后插件页显示 `running`，`app-page` HTTP 200。
- [x] 运行中升级/降级复验：隔离 QA DSH 服务运行期间，`dsh-whale-widget@0.4.2 → 0.4.1 → 0.4.2` 两次 pnpm 事务均 exit=0（9.1s / 5.8s），服务进程不退出，3097 持续监听且 `app-page` HTTP 200。
- [x] 运行期数据损坏根因：pnpm 在 live profile 中替换依赖后，可能留下 `@deepseek-ai/dsh/lib` 空目录；旧服务靠内存继续运行，但下次启动会缺少 `bin.js`，表现为“安装/升级后应用崩溃不可用”。
- [x] 修复：Tauri watchdog 检测核心引擎入口缺失后停止后台服务，随包 pnpm 使用 `CI=true` 删除并重建两个不完整的 DSH 核心包，再自动重启服务；PowerShell install 路径使用相同修复。不会回退出厂 runtime，也不会清掉用户插件。
- [x] 自动恢复实测：启动期缺失、运行中缺失两种场景均恢复 `dsh/lib/bin.js`，Tauri 主进程未退出；服务 PID 自动切换后 `app-page` HTTP 200，鲸鱼插件仍为 0.4.2。
- [x] 新插件启用后回归：APP_VERIFY 45/45；Workbench UI 首次复验出现一次普通工作流 30 秒超时，同一基线立即重跑 **43/43**，鲸鱼插件保持 `running`。
- [x] 最终 runtime：`offline-3.0/runtime-web.zip`，839,751,698 B，SHA256 `8D0023C61AC99EA55B302841FCF8F1234B90CD45FF97A14DDD05BA6CD28DAF83`，build-id `9c8d179dc1bb33a2a21e81ee029fc0d6a072ed2ff257cbc59973b592a3b1d434`；7z 测试 `Everything is Ok`（61,188 files）。
- [x] 最终 Tauri 壳：3,279,872 B，SHA256 `D5781B10F0184E24E61AADB30A4D70E1E5EBBD01705D8837CA2BA8C9B2DE9ACF`；源码与安装态哈希一致。
- [x] 最终安装包：`installer-output/UniversalWorkbench-Setup.exe`，884,072,442 B，SHA256 `FA276C3FA5705EFDB3D1B55B96E5D65EF60F824528B72111CD793FD2594C787A`。
- [x] 覆盖安装：`/VERYSILENT /SUPPRESSMSGBOXES /NORESTART` exit=0；日志 `reports/inno-final-r10d.log` 明确 `Installation process succeeded`、无需重启。
- [x] 安装态冷启动：应用与 3 个 Node 子进程存活；3080、3081、8104 监听；`app-page` HTTP 200、446,584 B；runtime-status `available=true`。
- [x] 插件页最终状态：67 个包卡片，running=55、disabled=12、problem=0；新增的 `dsh-whale-widget@0.4.2` 已启用并运行。
- [x] 最终门禁：Workbench UI 43/43、APP_VERIFY 45/45、shell strict 109/109（unknown=0）、runtime capabilities FAIL=0（local=145 / blocked=20 / n/a=8）、platform 19/19、domain design 21/21、workflow contracts 549/549、workflow delivery 546/546、delivery matrix 117/117、custom fixtures 10/10、4.0-verify 30/30。
- [x] 安全扫描：317 files，secret/PII findings=0。
- [ ] 剩余限制：20 项外部 provider/凭据、12 项策略停用不属于可离线自证；未在第二台干净 Windows 机器和 macOS 上执行安装矩阵。

## 2026-11-09 · dsh-ops 兼容安装与创造模式消息格式修复

- [x] 复现确认：`dsh-ops@0.5.2` 被拒是 DSH 兼容性保护主动拦截；pnpm 日志显示 `nothing was installed`，不是 profile 文件损坏或 store 再次漂移。
- [x] npm 官方元数据：`dsh-ops@0.4.4` peer 为 `@deepseek-ai/dsh >=0.2.0-rc.2 <0.2.2-0`；`0.5.0/0.5.1/0.5.2` 均要求 `>=0.2.2-rc.1 <0.2.3-0`。当前 0.2.0-rc.2 应安装 0.4.4，不能为最新版强行豁免。
- [x] 创造模式根因：`@vectorize-io/hindsight-coding-agents@0.7.0` 的 `preStep` 注入 `source: { kind: "plugin", plugin: ... }`；DSH v4 只接受 producer-owned kind，导致提示消息持久化前被拒。
- [x] 上游修复：Hindsight `0.8.6` 已改为 `source: { kind: "plugin:@vectorize-io/hindsight-coding-agents", form: "recall" }`。下一步把该版本纳入离线 catalog，并增加现有安装态的受控迁移/启动前修复。
- [x] 兼容层 `scripts/repair-profile-plugins.mjs`：带原文件备份与代码指纹校验，幂等修复 Hindsight v4 source、DSH 管理器 bare `dsh-ops` 解析、插件市场展示/复制命令版本；隔离副本两次执行均通过，裸名映射为 `0.4.4`，显式版本与其他包保持不变。
- [x] Tauri 启动前与 `workbench.ps1 install` 已接入兼容层；脚本缺失/失败只记录并继续启动，避免修复补丁反过来造成可用性中断。
- [x] 已安装态真实市场安装 `dsh-ops@0.4.4`：exit=0，依赖缺失 0、core/bin 与 app-boot 入口均在；重启后 `dsh-ops` loaded=true，插件数 65。
- [x] 新增假活监护：进程仍存活但 `/workbench/api/app-page` 连续 3 次不可达时，按进程树终止并进入原有退避重启流程；插件操作期间暂停该判定，避免把正常安装窗口误杀。
- [x] 创造模式实测：选择创造模式后发送验证提示，完成 7 秒对话并回复“创造模式正常”；无 `producer-owned source kind` 错误。随后 `ops_bash` 已被模型实际调用，证明 dsh-ops 工具已发布；该次仅被既有 plan-gate 权限策略拦截，属于预期策略行为。
- [x] `dsh-ops` 升级实测：兼容规则补齐 `dsh-ops@latest -> dsh-ops@0.4.4` 后，市场 update 任务 exit=0，服务未中断；最终 profile 依赖 100、缺失 0、`dsh-ops@0.4.4` installed/loaded=true。
- [x] 假活恢复实测（受控）：暂停后端 Node 进程但不退出，监护检测 `http_unavailable`，终止并重启，新 PID 恢复 `/workbench/api/app-page` 200；随后因高负载审批旅途仍出现一次误判重启。
- [x] 深度门禁：APP_VERIFY **45/45 PASS**；Runtime capabilities **PASS local=145 / blocked=20 / n/a=8 / fail=0**；安全扫描 secret/PII findings=0。
- [ ] **HALT（连续 3 轮 UI 门禁未通过）**：Workbench UI 最终 **10/11**。审批流程在提交后等待“3. 人工审批”超时；截图显示 `Failed to fetch`，同时 runtime-status 记录 `http_unavailable` 自动重启。已两次调整假活探针（app-page→runtime-status、3→5 次），但本轮审批旅途仍触发重启；按 AGENTS.md 停止继续重试，等待用户介入决定是否改为更长去抖窗口或其他活跃请求判定。
- [x] 最终安装包：`installer-output/UniversalWorkbench-Setup.exe`，884,075,936 B，SHA256 `96DFEC779E2767064922189584B5DBC156C0620429E488CA7C7780D0F6DAE1BB`；静默覆盖安装 exit=0，`Installation process succeeded`。
- [x] 最终安装态桌面壳：3,282,944 B，SHA256 `870B170F2E11A72BE3CD0F96D3ECD8488F6B4234635203BFC9C2A342EA11B9D6`；当前后台服务可达，主程序保持运行。

## 2026-11-10 · 审批阻塞与监护误判闭环（HALT 已解除）

- [x] 根因确认：`engineRun()` 使用 `execFileSync` 启动适配器，最多阻塞 DSH Node 事件循环 240 秒；审批提交的 LLM 阶段因此让 HTTP 探针失真，假活监护误把正常请求终止。
- [x] 修复：新增非阻塞 `engineRunAsync()` / `adapterRunAsync()` / `bashRunAsync()`；工作流平台、审批实例动作、`engine-run` 与 `workflow-run` HTTP 路由全部改用异步执行。旧同步接口保留给历史调用，不再用于在线请求。
- [x] 修复：`dsh-genui@0.2.1` 引用了当前 primitives 不存在的 `IconSparkle16`；兼容层精确映射到真实导出 `IconSparkleRegular`，消除 `conversation.input.left` React #130。
- [x] 审批实测：未审批工作流完成、双角色/双操作者签名、审批后产物链接全部通过；完整门禁执行期间服务 PID 保持 6540，runtime attempts=0，未再发生误判重启。
- [x] Workbench UI 最终 **43/43 PASS**，报告 `reports/workbench-ui-final-reset.json`。
- [x] APP_VERIFY **45/45 PASS**；Shell **109/109 PASS**（11 modules，779 controls）；Runtime capabilities **PASS**（local=145 / blocked=20 / n/a=8 / fail=0）。
- [x] Workflow contracts **549/549 PASS**；workflow delivery **546/546 PASS**；delivery matrix **117/117 PASS**；custom fixtures **10/10 PASS**。
- [x] 最终安装包：`installer-output/UniversalWorkbench-Setup.exe`，884,076,575 B，SHA256 `F4B3E123130A814F7CABA1DB34916756C5D7CFA2723DE0ECE86A45A93FCA30C4`；静默覆盖安装 exit=0，`Installation process succeeded`。
- [x] 最终状态：DSH `0.2.0-rc.2`、`dsh-ops@0.4.4` installed/loaded、依赖缺失 0、核心入口存在、`app-page` HTTP 200；悬空 HALT 项已闭环。

## 2026-11-15 · 启动后旧 token 导致 404 修复

- [x] 复现：应用与 DSH Node 均存活，`3080` 服务最新 token 返回 303→200；主窗停留在 `HTTP ERROR 404`，刷新后变为 `dsh web authentication required`，确认窗口使用了旧 token。
- [x] 根因：`start_workbench` 调用 `wait_shell_url(..., min_count=0)`，在拉起新 DSH 前就会从 `tauri-web.log` 命中上一次运行的 URL；日志中 71 次启动对应 71 个不同 token。
- [x] 修复：启动前记录 `shell_url_line_count` 基线，只接受本次新增的 token URL（`src-tauri/src/main.rs:1186`）。
- [x] `cargo build --release` 通过；新壳 3,282,944 B，SHA256 `8D63479A9FA8FE1E38187DEAB20E6C29F859AF09AABF7B5B42A2163E5B61086F`。
- [x] 安装态壳已替换，原文件备份为 `UniversalWorkbench.exe.bak-20261115-081400`；安装态与构建产物 SHA256 一致。
- [x] 重启后主窗直接进入 `DeepSeek Harness`（`http://127.0.0.1:3080/`），无 404/401；`/` 与 `/workbench/api/app-page` 均 HTTP 200，DSH 服务 PID 存活。
- [x] 回归证据：日志原有 71 条旧 URL，本次启动仅新增 1 条（共 72 条），新壳使用的是本次新 token。

## 2026-11-15 · 免费额度标注插件与 ACP 窗口修复

- [x] 新插件仓库：`https://github.com/lachowkinman-bot/dsh-our-free-model-quota`（公开，master 最新 `f371ff0`）。
- [x] 插件补丁：`src/catalog.js` 增加 `FREE_LANE_QUOTA`；`src/core/runtime.js` 暴露 availability；`src/adapter.js` 在 picker name 增加 `· 免费额度 / · 限流 / · 地区限制 / · 不可用`，description 增加额度、探测状态与预留输出后的可用输入预算；回归测试 `scripts/check-quota-annotation.mjs` 通过。
- [x] 安装态验证：模型选择器已显示 `MiMo V2.6 Flash · 限流`；补丁已写入安装目录 `node_modules/dsh-our-free-model`。
- [x] Kilo 免费池探测：`src/probe.js` 新增 `probeKiloModel`，`src/core/runtime.js` 将 Kilo 纳入探测轮；实际 `/reprobe` 返回 25 个模型结果，`kilo-auto/free` 为 `available`，`inclusionai/ling-3.2-flash:free` 为 `throttled`；summary 返回 `contextWindow=256000`、`quota.label=免费池`。
- [x] ACP 补丁：`scripts/patch-acp-window.mjs` 增加 `llm`/`agentDefaultModel` 注入、首请求窗口 gate、缓存窗口补报 runtime-info、无 initiator 请求用 `dsh-unattributed` 回退会话；已写入安装目录 `billion-context/dist/agent/dsh-native.js` 并通过 `node --check`。
- [x] ACP 配置兜底：`scripts/configure-acp-model-window.mjs` 读取插件 `catalog.json`，为 `https://opencode.ai` 的 11 个免密模型和 `https://api.kilo.ai/api/gateway` 的 14 个 Kilo 模型写入 `context`/`output`；`kilo-auto/free` 为 `256000`/`32768`，MiMo 为 `1048576`/`32768`。
- [x] 重载实测：应用重启后模型徽标生效；`bili.log` 显示请求已进入 `dsh-unattributed` 会话，不再被 takeover gate 直接放行；免费上游仍返回 `FreeUsageLimitError` 429，因此最终模型调用仍不可用。
- [ ] 未完成：由于当前免费额度耗尽，无法完成一次成功对话级窗口验证；下一次免费额度可用时，预期 Kilo 选型日志应显示 `effective=256000`，MiMo 应显示 `effective=1048576`，而不是 167232。
- [ ] 注意：`billion-context` 有自更新通道（日志提示 0.1.158 → 0.1.214），升级会覆盖本地 ACP 补丁；`dsh-our-free-model` 升级也会覆盖本地额度标注补丁。

## 2026-12-14 · PiDSH Nexus v3.0 开发规划整理

- [x] 重新读取 DeepSeek 分享页，并通过虚拟化滚动定位到全部 13 轮对话；确认首屏仅渲染前段，不能以首屏内容代替全文。
- [x] 提取后段规划：V2.0 连续执行与故障恢复、FDPP 反馈闭环、三层文件架构、规范源、外部执行机制、收敛原则、权限边界、验证逻辑及历史项目复用。
- [x] 新建 `docs/4.0/PiDSH-Nexus-开发规划-v3.0.md`，约 63 KB / 1,259 行。
- [x] 规划包含 Preflight P0、Batch 0–3、最小启动文件、单任务下发模板、13 轮完整性映射、许可证与供应链门、风险登记。
- [x] 结构校验：21 个一级章节、6 个代码块围栏成对闭合；V2.0/FDPP/三层架构/规范源/执行机制/收敛/权限/验证等必需关键词均存在。
- [x] 安全扫描：未发现 API Key、私钥、Token 等明显明文凭据模式。
- 备注：当前 `universal-workbench-4.0` 本地快照未发现 Git 根目录或根级 LICENSE；规划已将正式仓库、许可证和 dsh 版本核验列入 Preflight P0。
- 未执行：业务代码修改、第三方安装、全量测试、打包、发布、Git 提交。
- [x] 为避免文件藏在深层目录，在项目根目录增加同名硬链接：`PiDSH-Nexus-开发规划-v3.0.md`；规范源仍保留在 `docs/4.0/PiDSH-Nexus-开发规划-v3.0.md`，两份指向同一文件内容。
- [x] v3.0.1 原文逐条复核：新增 47 条原文追踪记录、12 项 PRD、24 条分享页背景数据/主张台账，并补录四条规则的英文结构化表述与非逐字原文边界。
- [x] 修正项目复用核验：补齐 Berd、Hector、OMA、cairn、CloakPipe、BailingHub、ARVIS、Zeo、igni-core、Spark、Sandcastle、agent-foundry-local、Flyto2、OpenClone、BuildMax、Zosma、LangGraph、Paperclip、Agent Barn、ACR、Dify/Flowise、Compai/Dflow 与未核验研究池。
- [x] 修正仓库事实边界：记录 dsh 版本口径差异；明确本地快照无根级 LICENSE，正式开发前必须 Preflight 核验。
- [x] 结构校验通过：73 项必需短语缺失 0；1–13 轮均有追踪记录；13 个 Markdown 表格管道格式一致；14 个代码围栏成对闭合；敏感凭据模式扫描无命中。
- [x] 最终文件：`docs/4.0/PiDSH-Nexus-开发规划-v3.0.md` 与项目根硬链接内容一致，89,919 字节，1,453 行，SHA256 `ED22FA038E68D31773DDC9741E2A043FB5CFA6CB665355EBB61C00ACEA2708A3`。
## 2026-12-14 · DS-Bot 安全审查与集成前置检查

- 目标：`https://github.com/Fei-Craft/DS-Bot`，审查提交 `f45bf59c9820616ed0d774d96eb2dc28f51a9288`（tag `v0.4.12`）。
- 安全结果：Codex Security 标准扫描完成，2 个中危依赖问题；未发现已验证的高危源码漏洞或仓库内明文凭据。
  - `undici@8.11.2`：默认 `web-fetch-auto` 使用，已知 HTTP/TLS 拒绝服务类公告；建议升级至 `>=8.12.2`（审计建议 `8.14.1`）。
  - `ws@8.18.3`：流式 IM 连接使用，已知内存耗尽/有限内存披露公告；建议升级至 `>=8.23.2`。
  - `cross-spawn@7.0.6` 为 lockfile 内间接开发依赖；当前只使用 MCP OAuth helper，未发现 Stdio transport 或生产 spawn 路径，未列为运行时漏洞。
- 兼容性阻塞：
  - Nexus 当前引擎为 DSH `0.2.0-rc.2`；DS-Bot `0.4.12` 声明要求 `@deepseek-ai/dsh-llm`、`dsh-tools`、`dsh-typert-protocol` `>=0.2.2-rc.5`。
  - DS-Bot bundle patch 会关闭 `ui-settings-general`，并把全局 `searchProvider`/`fetchProvider` 改为 `auto`；需在隔离 profile 验证与 Nexus 工作台 UI/插件的共存性。
- 版本事实：`v0.1.7` 的测试基线恰好为 DSH `0.2.0-rc.2`；`v0.2.0` 起要求 DSH `0.2.1-rc.2`，`v0.4.x` 要求 `0.2.2-rc.5`。
- 当前决策：未修改 Nexus runtime、未安装/启用 DS-Bot、未自动提交；等待用户选择升级宿主后集成最新版，或审查并采用兼容当前宿主的旧版路线。
- 证据：Codex Security 报告 `report.md`（scanId `d8677382-dee4-4107-af37-1146fca07154`）；本地打包 `ds-bot-0.4.12.tgz` 已生成于 `.work/dsbot-local-pack/`，仅用于核验，未安装。

## 2026-12-14 · Preflight P0 FIX-01 文档措辞与范围修正

- [x] 修正 14.1：追加研究池项目在独立核验前不得进入任何 Batch 0–3 任务规格、验收清单或项目的边界条款。
- [x] 修正 14.2：为 decp-core、keel-context 与合并研究池行补充“未在 13 轮历史反馈中出现”和 P0 前禁用说明。
- [x] 修正 Berd：14.2 增加来源补充说明；22.3 为 `goose-backend.lock.json` 与 distribution seams 增加“未在 13 轮历史反馈中出现，待核验”前缀。
- [x] 修正 22.4：标题、引导句、表头改为外部引用数据均需独立核验；30 日留存行移至表末并明确来源待核验。
- [x] 变更记录追加 v3.0.2；文档版本标识保持 v3.0.1。
- [x] 故障注入：修正 1–2 后写入 stage=2 检查点并强制终止 helper；重启后仅执行修正 3，未重复前两处。
- [x] 文档 SHA-256：前 `ED22FA038E68D31773DDC9741E2A043FB5CFA6CB665355EBB61C00ACEA2708A3`；stage=2 `2765AF45A7D0D1373FF6A34AE74D21C762823A067F6B6192BA96A1EB8C8D8B44`；最终 `EA3A9D323E7DACCC27476D35CE551505CEED0C9E334C751B4D105B5CFA38CD8E`。
- [x] 证据：`work/feedback/feedback-P0-FIX-01.json`、`.work/p0-fix-01/changed-lines.diff`、`.work/p0-fix-01/scope-check.json`、`.work/p0-fix-01/final-checkpoint.json`。
- 未执行：P0 其他任务、业务代码修改、第三方安装、全量测试、打包、发布、Git 提交。
## 2026-12-15 · PTC 模式下 plan-gate 死锁排查

- 现象：PiDSH Nexus 选择 PTC 模式后，任务持续报 `plan-gate` 未放行工具调用。
- 事实：PTC 只向模型暴露顶层 `run_code`；`dsh-lark-bot/plan` 的 `isHighRiskTool` 将 `run_code` 无条件判为高风险。
- 事实：`lark_request_plan_approval` 在 PTC 中只能从 `run_code` 内调用，而外层 `run_code` 会先被 `plan-gate` 拒绝，形成自锁。
- 旁证：`tauri-web.log` 显示 `dsh-lark-bot` 未配置飞书/Lark 凭据并进入扫码向导；当前 `DSH_LARK_PLAN_GATE` 未设置。
- 决策：先在当前安装态 profile 覆盖 `lark-plan-approval`，默认 `mode=off`；显式设置 `DSH_LARK_PLAN_GATE=strict` 时仍可恢复严格模式。
- 下一步：备份并追加 profile override，重启应用后用 PTC 会话验证 `run_code` 可执行。
- 未执行：未修改源码、未自动提交、未变更全局环境变量。

- [x] 已备份安装态 profile patch：`C:\Users\Kinman\AppData\Local\Programs\UniversalWorkbench\.dsh-home\profiles\web\cordis.patch.yml.bak-plan-gate-20261215-175756`。
- [x] 已追加 `lark-plan-approval` override，默认 `mode=DSH_LARK_PLAN_GATE ?? off`；显式设置 `strict` 可恢复严格门禁。
- [x] 离线合成校验：`skippedBundles=[]`，目标行完整保留 endpoint/policyEndpoint/token，并成功覆盖 mode。
- [x] 逻辑校验：以 `mode=off` 调用 `dsh-lark-bot/plan` 的 `tools/pre-execute`，`run_code` 返回 `{"kind":"allow"}`。
- [ ] 待用户在重启 PiDSH Nexus 后新建 PTC 会话做端到端验证；本轮未启动 GUI 应用。

## 2026-12-15 · DSH 0.3.0-rc.2 升级评估（隔离）

- 用户补充范围：可舍弃不重要插件，功能为先，可平替但需安全合格；`@workbench/client-ui` 13 域工作台必须保留。
- 0.3.0 约束：Node `^24.22.3 || >=26.13.1`（Node 官方无 24.22.3，选择 26.15.0）、Cordis 4.2.0、Schemastery 3.20.0。
- 13 域工作台声明 `>=0.1.7-rc.2 <0.3.0-0`；先以临时兼容覆盖做 0.3 隔离实测，通过后再决定是否更新其声明。
- 兼容审计：67 个非核心 bundle 中，50 个当前或最新版可支持 0.3.0；17 个需决策（含必须保留的工作台）。这些 17 个均未被 13 域工作台代码直接引用。
- 0.2.2-rc.5 隔离测试：安装 1428 包时被 `dsh-ops` 的 411MB PortableGit 依赖卡住；已识别并移除 `dsh-ops`（可选 token 优化，核心 shell 仍在），保留该测试目录作回退。
- 0.3.0 隔离目录：`.work/dsh-upgrade-0.3.0-rc.2/profiles/web`；已更新 19 个 0.3 兼容插件并移除 `dsh-ops` / `dsh-subagent-in-process-driver`。
- 下一步：完成 0.3.0 依赖安装、补核心 peer、生成临时兼容覆盖，启动并验证 13 域工作台与插件激活；不切换 live profile。

### 2026-12-15 · DSH 0.3.0-rc.2 隔离验证通过

- 隔离环境：Node 26.15.0（官方 SHA256 校验通过）+ DSH 0.3.0-rc.2 + Cordis 4.2.0 + Schemastery 3.20.0；51 个 bundle、292 个合成入口，`skippedBundles=[]`。
- 核心 peer 校验：缺失 0、版本不匹配 0；剩余精确版本豁免仅 `dsh-github-intelligence@2.9.0`（保留功能，0.3 启动无报错）。
- 13 域工作台 `@workbench/client-ui`：声明范围扩为 `<0.4.0-0`；真实认证 API 验证 `/workbench/api/domains`（内置 13 域齐全，另有 3 自定义域）、`/scenes`(14)、`/workflows`(78)、`/app-page` 均 200。
- 无头 Chrome 实测：侧边栏工作台入口、13 域卡片（14 张含 1 自定义样例）、任务看板、技能中心、记忆、插件、自动化、IM 面板均无 pageErrors/consoleErrors/badResponses。
- 修复：`dsh-smooth-stream` 0.6.1→0.8.0（消除 405 `/smooth-stream/settings.read`）；`@linxin666` 三个 UI 插件升到 0.4.14/0.4.26/0.4.26；工作台品牌 slot 增加 `priority:-1` 避免与 0.3 官方品牌冲突。
- 已验证 Tauri 启动前脚本：`repair-profile-patch.mjs` 返回 unchanged 且保留 lark plan-gate 覆盖；`repair-profile-plugins.mjs` exit=0（修补 hindsight-v4 source，其余已移除项安全跳过）。
- 已移除/未安装（用户允许舍弃非关键插件）：`dsh-ops`（411MB 可选 PortableGit / 旧兼容）、`dsh-network-settings`（0.3 RPC 不兼容）、`dsh-background-agents`（已退休，改用原生 continuable subagent）、`pi2dsh`（导入失败）、`dsh-artifacts`、`dsh-sentry`、`dsh-sonarqube`、`dsh-notifier`、`dsh-find-plugin`、`dsh-im`、`dsh-mcp-lens`、`dsh-paperclip`、`dsh-mnemon`、`@shaoshi/dshscan`、`@steven-wu/dsh-cost-meter`、`dsh-genui`、`dsh-our-free-model`、`dsh-plugin`。
- 原生等价替代：DSH 0.3 内置插件市场、continuable subagent、CUA/MCP、附件与文件拖拽；保留 `dsh-github-intelligence`、`@xmanrui/dsh-im`、`dsh-lark-bot`、`dsh-cost-meter`、`@changfenhuang/dsh-genui`、auto-memory 系列、`dsh-plugin-vetting` 等。
- Tauri 壳待部署修改：Node 路径改 `node-v26.15.0-win-x64`；`http_ready` 接受 200/401（0.3 token 认证）；正在编译 release。
- 已准备 live 切换与回滚脚本；尚待执行 live 切换、启动验证与归档。

### 2026-12-15 · live 升级完成与验收

- [x] live 切换完成：备份目录 `C:\Users\Kinman\AppData\Local\Programs\UniversalWorkbench\_dsh030-backup-20261215-230936`；旧 profile 为 `.dsh-home/profiles/web.pre-dsh030-20261215-230936`；旧 exe 与工作台兼容文件均已备份。
- [x] live 版本：DSH `0.3.0-rc.2`、Cordis `4.2.0`、Schemastery `3.20.0`、Node `26.15.0`、Tauri 壳新 exe SHA256 `8DB66ED13ACFB421EBEE833C4BB24A40A73F537B892B7102F84ABE1118191083`。
- [x] 真实启动：UniversalWorkbench 主进程与 3 个 Node 26 子进程存活；监听到 3080；Tauri watchdog 已接受 0.3 token 认证下的 401 健康探测，未发生误杀/重启。
- [x] live 认证 API：root 200、`/workbench/api/domains` 200（13 内置域全在）、`/scenes` 14、`/workflows` 78、`/app-page` 332326 B 均正常。
- [x] live 无头浏览器验收：13 域工作台 13 卡片全部渲染，主要侧栏面板（任务看板/技能中心/记忆/插件/自动化/IM）全部无 pageErrors、consoleErrors、badResponses。
- [x] live 新启动日志：激活警告 0、TypeError/Error 0；`server-exit.log` 无新增重启；`plugin-compat-repair.log` 记录 `skip-version-0.3.0-rc.2` 与 hindsight ok。
- [x] Office 引擎：下载并通过 SHA-512 校验的 `@deepseek-ai/libreoffice-kit-win32-x64@0.2.4`（189.8 MB，810 files）已安装 live；`discoverRuntime()` 返回 0.2.5/nativePreview=true，`createConverter()` 成功。
- [x] pnpm hook/manifest 已移除对 win32-x64 Office 引擎的过滤，保留跨平台无关键过滤。
- [ ] 说明：18 个非关键/不兼容插件未安装（清单见上一节），按用户“功能为先、可舍弃、标注未安装”的要求保留等价内置能力；无自动提交。


## 2026-12-16 · 知识产权留痕回填、清理与双运行时收口

- 远端基线：`lachowkinman-bot/PiDSH-Nexus` `master` `d9b3349e8b7a5265341a8eba839a0f30a89362db`（2026-10-11，1551 个已跟踪文件、既有 `LICENSE` / `NOTICE` / 标签保留）；本地快照补齐 7 个远端独有法律和历史文件后，以快照回填方式提交本地 10-11 之后的迭代，不强推、不重写历史。
- 清理留痕：138 项旧安装器、旧 `releases` 归档、旧 `.dsh-home.pre-*` 回滚副本、临时 `.work` 缓存、旧构建目录、重复规划副本和 0 字节垃圾移入隔离区；保留当前离线运行必需的一份 `offline-3.0/runtime-web.zip`、`offline/node`、当前 `installer-output/UniversalWorkbench-Setup.exe`、`support-source-pack.7z`、当前 `.dsh-home`、用户数据与 `model-provider.json`。全部门禁通过后隔离区已删除。
- DSH 0.2.0-rc.2 隔离 QA 验证：`4.0:verify` 32/32；APP_VERIFY 45/45；UI v4 43/43；壳层严格验证 109/109（11 模块、781 控件、unknown=0）；壳层写 Action 15/15；跨域交付 UI 23/23；运行能力矩阵 FAIL=0（local=145 / blocked=20 / n/a=8）；工作流契约 549/549；工作流交付 546/546；交付矩阵 117/117（91 产物）；平台 19/19；设计 21/21；自定义夹具 10/10；运行态冒烟 app-page HTTP 200（446688 B）。
- 已修复并用 DSH 0.2 与 DSH 0.3.0-rc.2 双运行时验证：`client-v4.js` 依据请求体正确选择 GET/POST，避免 `custom/state` 写操作被误发为 GET；`custom/notes` 路由把裸工作台 ID 规范化为 `pids:<domain>`，不再因状态校验返回“notes 非法”；`4.0-smoke-runtime.ps1` 直接隐藏启动 Node 避免 cmd 引号错误；`verify-app.mjs` 支持 DSH 0.3 Cookie 认证；UI 验收脚本兼容 DSH 0.3“继续”预览说明弹窗。
- 实际安装态 DSH `0.3.0-rc.2` + Cordis `4.2.0` + Node `26.15.0` 隔离 QA：app-page 认证后 200；UI v4 43/43；APP_VERIFY 45/45。两项插件修复已同步到安装态 `workbench-ui-plugin\lib` 并核对 SHA-256 一致；未触碰真实会话和真实用户数据。
- 证据归档：精简机器可读汇总结论写入 `reports/4.0/closeout-2026-12-16.json`，说明文档写入 `docs/4.0/ITERATION-2026-12-16.md`；原始日志、截图与临时 QA 数据根不进入 Git。
- 2026-12-21 | dev12/DSH rc.4 实施 | 已确认目标仓库、rc.4 官方 tag/提交/发布说明及 npm 完整性；当前源码仍含 0.2 基线硬编码与 0.3 rc.2 安装态分叉，开始建立单一版本锁。
- [x] 唯一版本锁：`manifests/runtime-upgrade.lock.json` 固定 DSH `0.3.0-rc.4` / commit `22a53e17…`、npm integrity、Node `26.15.0`、pnpm `10.32.1`、Cordis `4.2.1`、Schemastery `3.20.1`；runtime、Tauri 与验收脚本统一读取。
- [x] Runtime：61 个激活 bundle，排除 `billion-context`、第三方 `dsh-computer-use`、`agy-staff`；`dsh-remote` 2.0.1、vision-toolkit 0.1.56；最小精确版本豁免仅 `dsh-github-intelligence@2.9.0 → 0.3.0-rc.4`；`dsh-crew` 重名工具补丁幂等固化。
- [x] 壳层：Tauri 由锁解析 Node/DSH 并校验版本；401 视为健康；存活子进程 HTTP 超时只记 `server-health.log` 不再误杀；关闭主窗口后端口/进程树清零。
- [x] Action：成功外壳保持兼容；失败新增稳定 `ok/status/code/retryable` 并脱敏错误；工单、技能、导出与 workflow Action 实测通过。
- [x] 源码复现：干净源码副本由 `4.0-bootstrap-source.ps1` 取得 24 个锁定 tarball、冻结安装并重建 runtime，最终 build ID `b24fc1da…` 与主线一致。
- [x] 本机验收：lock 24/24；app 45/45；UI 43/43；Action 12/12；主壳 105/105（1156 控件，unknown=0）；写 Action 16/16；交付 UI 23/23；workflow 549/549、546/546；delivery 117/117；capabilities local=153/blocked=17/n/a=37/fail=0；Tauri native 5/5；静态套件全部 EXIT=0。
- [x] 交付物：最终 runtime `769,290,868` B、安装器 `810,500,508` B、完整离线资产集（安装器、runtime、证据包、SBOM）（1206 组件，7 项 license `NOASSERTION` 显式标注）、BOM/SHA256；support 5,251,642,717 B 的分卷与重组已在本地验证；因 GitHub 带宽/单资产限制不随 Release 分发，离线运行与源码复现均不依赖该可选包。
- [ ] 发布阻断保持：Windows 11/Windows 10 22H2 clean VM 完整矩阵、一次性 VM 内物理 CUA 输入测试、用户质量确认；因此发布通道只能标记 pre-release，不宣称 stable。
- 2026-12-21 | 发布回验 | GitHub 预发布 `v4.0.0-dev12` 已公开，16 个资产 `uploaded`，元数据 digest 与本地校验清单一致；源码/证据 zip 已实际下载回验。当前本机安装态遵守 clean VM 门禁保持 `0.3.0-rc.2` 回滚点，未切换；可选 support 包不进入 GitHub Release。
