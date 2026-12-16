# Current Candidate · 2026-10-11（宿主服务存活修复 + 工作台 UI 提级）

- Version: `4.0.0-dev11`（含 dev8 三入口、dev9 运行时层、dev10 市场 v2；dev8-dev10 未单独发布）
- Build ID: `507f1c223c9adbb54f0127f4eec0783f955af2356cd1b14ed3560c6ab4e9ba62`
- Engine: `@deepseek-ai/dsh@0.2.0-rc.2`（npm 官方 tarball sha256 `bd27847c…f38859`；overrides 与 23 条精确豁免见 `manifests/runtime-web.package.json` 与 `templates/runtime/compatibility.json`）
- Installer: `installer-output/UniversalWorkbench-Setup-4.0.0-dev11.exe`（594,524,168 B，sha256 `7A10629390F12D2F710BCDA6A29AD259C6F6A6405ED8EABBBAB6724333786DC2`）；安装态壳 exe sha256 `66B8D3E57B00C7F44F51A19BD245B2382947FD5AD03C9D2A0B3CF20EF4ABC179`（静默安装 exit=0，`/LOG` 固化）。
- 本轮修复（对应用户报告的 7 条问题）:
  - 根因：关窗服务被杀——原 `on_window_event` 对任意窗口 CloseRequested 都结束后端；现仅 `main` 窗口触发，且用 `taskkill /T` 清理进程树；主窗关闭 = 整体退出应用。
  - 新增服务监护：2s 检测、退出留痕（`server-exit.log` / `server-runtime.json`）、自动重启（3 次/10 分钟，3s/10s/30s 退避，优先复用原端口）、成功后迁移窗口；预算耗尽显示明确错误页。服务以 `--unhandled-rejections=warn` 启动。
  - 端口策略 3080-3180（跳过第三方插件默认位 3081/3082）。
  - #1 域卡片标题兜底（`label || id.toUpperCase()`）；#3 市场截图 onError 占位 + 已安装关联键归一化；#2 开发规范窗口 HTML 渲染；#5/#6 连接横幅（5s 自动重试 + 手动重试 + 恢复提示）与"服务日志与重启记录"卡片。
  - UI 提级：设计令牌 + 面板 CSS（hover/focus/截断/滚动条）、13 域网格/市场卡片/三步向导 stepper/域详情分段 tabs/顶栏与切换器重构；数据契约与勾稽校验零改动。
- Status: 本机 QA + 安装态全绿候选（唯一例外：已证实的第三方槽位崩溃，见证据 README）；preview/stable 标记待 Windows 10/11 clean VM（H10）。
- Verified（本机）: UI v4 **43/43**（开发壳）/ **42/43**（安装态，唯一失败 = 第三方 `conversation.input.left` React #130）；宿主监护 **8/8**（自动重启 18.7s、端口复用 3080、关驾驶舱不杀服务、主窗关闭无孤儿）；shell strict **109/109（unknown=0，1800 控件）**；APP_VERIFY **45/45**（安装态）；`4.0-verify` ok（31 项）；`design:verify` 21/21；`verify:workflow-contracts` 549/549；`verify:workflow-delivery` 546/546；`capabilities:verify` **FAIL=0**（local=145 / blocked=20 / n/a=8）；`custom:verify-fixtures` 通过。
- 安装须知（exit=5 根因沿用）：应用被强制结束后可能遗留 `{app}\offline\node` dsh 子进程占用文件（dev11 起正常关闭主窗会清理进程树；异常强杀后如遇 exit=5，先清理 node 进程再装）。静默安装前请正常关闭应用。
- Not run: Windows 10/11 clean VM 完整矩阵（H10）；目标机 development-rebuild 复验；DSH 插件包（.tgz）重启后的整链 UI 验证。
- Evidence: `reports/workbench-runtime-dev11/`（cleanup-strays / inno-dev11.log / shell-strict / workflow 三套 / capabilities / 4.0-verify / custom-fixtures / supervision / UI v4 dev+installed / ui 与 ui-installed 截图）、`docs/adr/ADR-0019-宿主服务监护与工作台UI提级.md`；GitHub 推送点仍为 3.0 仓库 master / release-preview @ `d9b3349`（本轮未提交/未推送，验收后另行授权）。
