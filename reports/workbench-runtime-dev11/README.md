# dev11 证据包：宿主服务存活修复 + 工作台 UI 提级（2026-10-11）

> 版本 `4.0.0-dev11`｜安装包 `installer-output/UniversalWorkbench-Setup-4.0.0-dev11.exe`（594,524,168 B，sha256 `7A106293…6DC2`）｜安装态壳 exe sha256 `66B8D3E5…C179`｜静默安装 `exit=0`

## 文件

| 文件 | 说明 |
|---|---|
| `cleanup-strays.json` | 实施前遗留进程清理留痕（PID/路径/动作：4060、25840 已停；2516 自行退出；Codex cua_node 保留） |
| `inno-dev11.log` | dev11 静默安装 `/LOG`（最终一次重装，exit=0） |
| `workbench-v4-ui-dev.json` | 开发壳 UI v4 门禁 **43/43**（含 6 条 dev11 新旅程） |
| `workbench-v4-ui-installed.json` | 安装态 UI v4 **42/43**（唯一失败 = 第三方 `conversation.input.left` React #130 控制台噪音） |
| `supervision.json` | 安装态宿主监护 **8/8**（杀服务→18.7s 自动重启；端口复用 3080；关独立驾驶舱不影响服务；关主窗应用退出且无孤儿） |
| `verify-app-installed.json` | 安装态 APP_VERIFY **45/45** |
| `shell-strict-dev11.json` | 壳严格门禁 **109/109，unknown=0**（1800 控件） |
| `4.0-verify.json` | `4.0-verify` **ok=true**（31 项） |
| `capabilities.json` | 能力矩阵 **FAIL=0**（local=145 / blocked=20 / n/a=8） |
| `workflow-contracts.json` / `workflow-delivery.json` / `domain-work-design.json` | 549/549、546/546、21/21 |
| `custom-fixtures.json` | 自定义工作台夹具全过（含正反例） |
| `ui/` | 修复点截图：13 域标题、市场截图、向导 stepper、服务日志卡片（开发壳） |
| `ui-installed/` | 最终安装版走查截图（15 张，Playwright 全量旅程产物） |
| `installed-shell.url` | 安装壳 URL（token 已掩码） |

## 复跑命令（本机）

- 开发壳（QA 数据根 `<uw4-dev8>`，端口 3810，需干净网络环境）：
  - `node scripts/verify-workbench-ui-v4.mjs <url-with-token> reports/workbench-runtime-dev11/workbench-v4-ui-dev.json`
  - `node scripts/verify-shell-modules.mjs --url <url> --strict --exercise-reads --out reports/workbench-runtime-dev11/shell-strict-dev11.json`
  - `PIDSH_RUNTIME_PROFILE=<qa>\dsh-home\profiles\web node scripts/verify-runtime-capabilities.mjs`
- 安装态（应用未运行；脚本自行启动/关闭）：
  - `node scripts/verify-server-supervision.mjs --out reports/workbench-runtime-dev11/supervision.json`
  - `node scripts/verify-app.mjs --url <installed-url> --out reports/workbench-runtime-dev11/verify-app-installed.json`
  - `node scripts/verify-workbench-ui-v4.mjs <installed-url> reports/workbench-runtime-dev11/workbench-v4-ui-installed.json`

## 已知残留与环境说明

- 第三方残留（非本轮改动）：`conversation.input.left` React #130（安装态控制台；来自 DSH 客户端 bundle）、`dsh-sonarqube`/`dsh-sentry` 无凭据报错、`dsh-artifacts` 版本拒绝激活（均登记不修）。
- 沙箱注意：在本仓库执行需要子进程/浏览器的门禁应使用提权（沙箱会拦截 spawn 并注入假代理 `127.0.0.1:9`，会表现为 `MODEL_UNAVAILABLE`——环境问题非代码缺陷）。
- 未运行项：Windows 10/11 clean VM 矩阵（H10）、目标机 development-rebuild、DSH 插件包（.tgz）重启后整链 UI 验证。
