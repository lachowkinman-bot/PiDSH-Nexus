# ADR-0019：宿主服务监护与工作台 UI 提级（dev11）

- 状态：已实施（2026-10-11）
- 关联：ADR-0017（0.2.0-rc.2 升级）、ADR-0018（集成层与自定义工作台）
- 证据：`reports/workbench-runtime-dev11/`（清理留痕、UI 门禁、监护验收、安装日志）

## 背景

用户在安装版（4.0.0-dev10）报告 7 项问题，静态排查后确认其中 #2-#6 为同一根因链：

1. `src-tauri/src/main.rs` 的 `on_window_event` 对**任意窗口**的 `CloseRequested` 均执行 `child.kill()`。
   桌面壳用 `window.open` 打开独立驾驶舱 / 开发规范 / 草稿预览，用户关闭其中任一窗口即**杀掉整个 DSH 后端**；
   主窗口继续存在，于是所有 `fetch` 失败（"Failed to fetch"）、新窗口连接拒绝（"ERR_CONNECTION_REFUSED"）、
   设置页"重新连接中"、Agent 预设/插件市场不可用——即报告中的 #2/#3/#4/#5/#6。
2. 宿主没有服务监护：后端子进程一旦退出，没有任何重启与状态暴露。
3. 端口探测范围 3080-3090 与随包第三方插件默认端口重叠（实测 dsh-pocket 占 3081、dsh-notifier 占 8104），
   互相抢端口时依赖插件兜底，属可避免的不稳定源。
4. 关闭主窗口仅 `child.kill()` 顶层进程，孤儿 node 子进程残留（dev9 的 exit=5 根因同源）。

自动化门禁此前未捕获该缺陷：UI 旅程在浏览器中运行，不经过 Tauri 的窗口关闭路径；安装态验收也没有"关窗"步骤。

## 决策

### 1. 窗口生命周期（根因修复）

- 仅 `main` 窗口的 `CloseRequested` 触发服务结束；`RunEvent::Exit` 兜底清理。独立窗口关闭不再影响后端。
- 结束服务使用**进程树终止**（Windows `taskkill /PID <pid> /T /F`，失败时回退 `Child::kill`），消除孤儿进程。

### 2. 服务监护与自动重启（用户选择"自动重启 + 横幅"）

- 监护线程每 2s `try_wait`；检测到退出后记录 `{at, port, exit_code}` 至 `.dsh-home/logs/server-exit.log` 并更新标记文件。
- 自动重启预算：10 分钟窗口内最多 3 次尝试（含失败），退避 3s/10s/30s；优先复用原端口，被占则重新探测。
- 重启成功：重读 `tauri-web.log` 中**新增**的 `dsh web:` 行（含新 token），主窗口导航到新 URL，
  独立窗口按原 path/query 迁移到新 origin；`tauri-web.log`/`err.log` 改为 append 模式保留历史。
- 预算耗尽：停止自动重启，主窗口导航到内嵌错误页（原因 + 日志路径），并在标记中置 `exhausted`。
- 进程级加固：服务以 `NODE_OPTIONS=--unhandled-rejections=warn` 启动，插件侧未处理拒绝不再杀死整个宿主。

### 3. 端口策略

- 候选端口 3080-3180，跳过 3081/3082（随包 dsh-pocket 代理默认位），仅绑定 127.0.0.1。

### 4. 运行时状态契约（新增）

- 宿主写 `.dsh-home/logs/server-runtime.json`（`pids-nexus/server-runtime/v1`：port/pid/started_at/last_exit/attempts/exhausted）。
- 插件路由 `GET /workbench/api/runtime-status`（`pids-nexus/runtime-status/v1`）汇总该标记与三份日志尾部，
  供面板连接横幅（自动恢复提示）与"运行与回退 → 服务日志"卡片消费。

### 5. 客户端韧性

- `api()` 统一上报连通状态：失败 → 顶部横幅"本地服务连接中断，正在自动重试（5s）+ 手动重试"；
  恢复 → 自动重跑 `refresh()` 并提示"已自动恢复"。

### 6. 工作台 UI 提级（只动表现层）

- 设计令牌 + CSS 注入（`.uw-*`）：悬停/聚焦/滚动条/两行截断等 inline 样式无法表达的交互状态；
  基础组件（按钮/卡片/标签/输入/表格）统一 class 与状态。
- 重点重构：13 域网格（域色 rail + 标题非空兜底 + 指标大字 + 等高卡片）、市场卡片（截图优先 + onError 占位 +
  已安装关联键归一化）、三步向导（号码 stepper）、域详情（分段 tabs）、全局顶栏与工作台模式切换器（分段控件）。
- 应用本地技能：`design-taste-frontend`、`make-interfaces-feel-better`、`design-system`、`frontend-ui-visual-gate`，
  并以 `browser-qa`/Playwright 截图做回归；数据契约、fetch 与计算零改动。

### 7. 门禁扩展

- UI v4 新增旅程：域卡片标题非空与数量对账、样例截图 `naturalWidth>0`、已安装样例显示"打开"、
  开发规范窗口（HTML 渲染）、断连横幅出现与恢复、服务日志卡片与 `runtime-status` 形状。
- 新增安装态脚本 `scripts/verify-server-supervision.mjs`（杀服务→自动重启、关独立窗不影响服务、关主窗无孤儿）
  与 `scripts/close-window-by-title.ps1`（WM_CLOSE 辅助）。

## 后果

- 关闭独立窗口不再误杀后端；后端意外退出可自愈并对用户可见；孤儿进程不再残留。
- 若某插件**反复**导致进程退出，3 次预算耗尽后应用停在明确错误页（含日志路径），避免无限重启循环；
  下一轮如捕获到具体插件证据，再决定 profile 级开关（本轮无证据则不猜测、不改第三方插件）。
- 面板新增两个控件（"重试"、"查看服务日志"）已登记 `manifests/shell-module-actions.json`。

## 备选与否决

- 弹窗确认后重启 / 不自动重启：用户明确选择"自动重启 + 横幅"。
- 引入进程 supervisor 依赖（如 windows-service）：否决——无新依赖原则，std 线程 + `try_wait` 足够。
- 运行时层全量换框架（React 组件库）：否决——现有内联 + 单文件客户端结构下，令牌/class 注入即可达成目标且回归面最小。
