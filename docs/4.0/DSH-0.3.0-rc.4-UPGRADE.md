# DSH 0.3.0-rc.4 升级与兼容记录（4.0.0-dev12）

## 上游基线

- 仓库：<https://github.com/deepseek-ai/deepseek-harness>
- 标签：`dsh-v0.3.0-rc.4`
- 提交：`22a53e17f6b4c38096bfa655da76c46f2f9887b3`
- npm 包：`@deepseek-ai/dsh@0.3.0-rc.4`
- npm integrity：`sha512-oFCpk2UMNSwwVECCq7HIbOD7zwg7z9CXkaDKXhUd00AdsE7fG6WFd4P32AN+qmO+uwvloK5QqHMReu1823p37Q==`
- tarball SHA-256：`b4fb1d441a2249ad0fbfdadbe43962dc9361ec90186921b9c8e93d615ace8382`

`rc.2 → rc.4` 共 102 个官方提交。主要变化是 rc.3 默认启用 Computer Use 并修复 Windows 输入释放、UWP 过滤、缩放截图和预览指针，以及 rc.4 允许 Bash 执行时省略 `description`。同一版本还要求需要 Node `^24.22.3 || >=26.13.1`、Cordis `4.2.1` 与 Schemastery `3.20.1`。

## 唯一事实源

`manifests/runtime-upgrade.lock.json` 锁定候选版本、上游提交、npm 完整性、Node/pnpm、Cordis/Schemastery、runtime 清单、pnpm 锁与离线依赖清单。构建脚本、Tauri 壳、验收脚本和 dev12 安装器均从这里读取版本，不再维护旧的 0.2 源码基线。当前本机安装态按发布门禁保留 `0.3.0-rc.2` 回滚点，clean VM 通过前不切换。

`templates/runtime/runtime-web.pnpm-lock.yaml` 是冻结依赖锁；`manifests/runtime-offline-dependencies.json` 记录锁中所有文件 tarball 的公开来源、SHA-256 与 SHA-512 integrity。`scripts/4.0-bootstrap-source.ps1` 只联网取这些公开锁定依赖，随后完成冻结安装和 runtime 打包。

## 组件与插件结果

- 运行能力矩阵共 98 条目，61 个 bundle 激活；本地可验证 153 项全部通过，17 项因用户未提供外部凭据/服务而明确标记 `BLOCKED_EXTERNAL`，37 项不适用，FAIL=0。
- `dsh-remote` 由 2.0.0 升至 2.0.1；`@anionex/dsh-vision-toolkit` 由 0.1.55 升至 0.1.56。
- `dsh-github-intelligence@2.9.0` 只有精确版本豁免 `0.3.0-rc.4`；除该条外没有宽范围版本放行。
- 第三方 `dsh-computer-use@0.3.1` 不激活，避免与 rc.4 内置 CUA 形成第二套桌面控制实现；CUA 跟随上游默认启用，保留首次使用及操作授权。
- `billion-context@0.1.219` 只验证到 DSH 0.2.0-rc.2，rc.4 启动会出现未测试警告与 18787 bili 代理循环失败，已从默认运行集移除，回退到内置 compaction。
- `agy-staff` 依赖本机未安装的外部 `agy` CLI，且需要 Git 依赖，不进入离线运行集。
- `dsh-crew-hub` 的 `disableGenerateImage: true` 由出厂 patch 与幂等兼容脚本共同保证，保留 `dsh-image-gen` 的唯一 `generate_image` 注册。
- `dsh-whale-widget` 在 rc.4 使用自带回环/同源校验，启动日志保留一条非阻断说明，所有路由仍只绑定 `127.0.0.1`。

## 壳层与 Action

- Tauri 从 runtime 锁解析 Node/DSH 路径并校验 DSH 包版本，删除旧版本硬编码。
- 未认证 `GET /workbench/api/runtime-status` 返回 `401` 被视为存活；watchdog 只在受管子进程退出或 runtime 文件损坏时重启，HTTP 探测短时超时只写 `server-health.log`，不再杀死仍存活的服务。
- 本机真实 Tauri 启动验收：`401`、runtime marker、无 `server-exit.log`/`server-health.log` 误重启、关闭主窗口后端口与子进程全部释放。
- 本地 Action 成功响应保持原外壳；失败统一增加 `ok:false`、稳定 `status`、`code`、`error`、`action`、`retryable`。`ACTION_REJECTED`、`ACTION_CANCELLED`、`ACTION_TIMEOUT`、`ACTION_UNAVAILABLE`、`ACTION_FAILED` 覆盖拒绝、取消、超时、依赖不可用和未知错误，错误文本会移除 token/Bearer/API key。

## 已执行的验收

| 门禁 | 结果 |
|---|---:|
| runtime 锁与离线依赖 | 24/24 PASS |
| 干净源码副本获取依赖并重建 runtime | PASS |
| 隔离离线初始化 | PASS，61 bundles |
| 隔离 runtime 启动与认证 app-page | PASS，200 |
| `verify-app.mjs` | 45/45 PASS |
| `verify-workbench-ui-v4.mjs` | 43/43 PASS |
| Action 响应契约（单测 + 实机） | 12/12 PASS |
| 主壳严格清单 | 105/105 PASS，11 模块，1156 控件，unknown=0 |
| 主壳写 Action | 16/16 PASS |
| 跨域交付 UI | 23/23 PASS |
| 工作流契约 | 549/549 PASS |
| 工作流交付矩阵 | 546/546 PASS |
| 交付矩阵 | 117/117 PASS，91 产物 |
| 运行能力矩阵 | local=153，blocked=17，n/a=37，fail=0 |
| 平台 / 设计 / 自定义夹具 | 19/19 / 21/21 / EXIT=0 |
| Tauri 原生启动与关闭 | 5/5 PASS |

机器可读汇总见 `reports/4.0/dev12-acceptance.json`。没有凭据的外部模型、IM、远程记忆和付费生图没有宣称调用成功，只验证了正确阻断与本地能力。

## 仍待 clean VM 完成

以下项目不能由当前单机或静态扫描替代，因此 `4.0.0-dev12` 仍是预发布候选：

- Windows 11 与 Windows 10 22H2 无开发工具、非管理员 clean VM 的断网完整安装矩阵。
- 在一次性 clean VM 中实际注入 CUA 输入，复验取消/失败后的按键鼠标释放、UWP 临时窗口排除与缩放截图。
- Windows 10 上的安装、本地 Action、升级和回滚冒烟。
- 用户对真实桌面体验与可选插件选择的最终质量确认。