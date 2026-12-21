# Current Candidate · 4.0.0-dev12（DSH 0.3.0-rc.4）

- Version: `4.0.0-dev12`，GitHub pre-release tag `v4.0.0-dev12`
- Upstream: `dsh-v0.3.0-rc.4` / commit `22a53e17f6b4c38096bfa655da76c46f2f9887b3`
- Engine: `@deepseek-ai/dsh@0.3.0-rc.4`，npm integrity `sha512-oFCpk2UMNSwwVECCq7HIbOD7zwg7z9CXkaDKXhUd00AdsE7fG6WFd4P32AN+qmO+uwvloK5QqHMReu1823p37Q==`
- Toolchain: Node `26.15.0` / pnpm `10.32.1` / Cordis `4.2.1` / Schemastery `3.20.1`
- Runtime build ID: `b24fc1dabb23001a5a2c5ce875266914e7797c4d2a50e7d70440915424761039`
- Runtime 与安装器 SHA-256：见 Release 资产 `SHA256SUMS.txt` 与 `BOM.json`
- Status: **本机与隔离验收全绿预发布候选**；Windows 10/11 clean VM 与物理 CUA 输入门禁未完成，不宣称 preview 完成或 stable。

## 本轮结果

- 源码、离线 runtime、Tauri 壳与 dev12 安装器统一到唯一 `manifests/runtime-upgrade.lock.json`；Tauri 按锁解析 Node/DSH 并校验版本，移除旧版本路径硬编码。当前本机安装态按门禁保留 `0.3.0-rc.2` 回滚点，尚未切换。
- `rc.2 → rc.4` 行为覆盖：CUA 默认启用与授权保留、Windows 输入修复包存在、Bash 省略 `description` 可执行；物理输入测试留待一次性 clean VM。
- 61 个激活 bundle 冷启动无跳过、无导入/挂起/激活错误；运行能力矩阵 local=153、blocked=17、n/a=37、fail=0。
- Tauri 实测未认证健康探测为 401；watchdog 不再因存活子进程的 HTTP 短时超时误杀；关闭主窗口后端口和进程树清理完成。
- 本地 Action 失败统一为稳定机读响应并脱敏错误文本；主壳 105/105、写 Action 16/16、跨域交付 UI 23/23、应用自检 45/45、工作台 UI 43/43。
- 干净源码副本可通过 `scripts/4.0-bootstrap-source.ps1` 取得锁定依赖、重建 runtime 并断网运行；完全断网目标机使用 Release 完整交付资产。

## 已知边界

- `billion-context@0.1.219`、第三方 `dsh-computer-use@0.3.1`、`agy-staff` 已从默认运行集移除；`dsh-notifier@0.13.1` 保持可选不可用。
- `dsh-whale-widget` 在 rc.4 使用自带回环/同源校验，启动会留下一条非阻断说明。
- 真实模型、IM、远程记忆和付费生图需用户自备凭据；离线验收只证明正确阻断、本地能力和 UI 契约，不宣称外部调用成功。
- Windows 10/11 clean VM、物理 CUA 输入释放/UWP/缩放截图、Windows 10 回滚冒烟与用户质量确认仍为发布阻断。

机器可读汇总见 `reports/4.0/dev12-acceptance.json`，详细说明见 `docs/4.0/DSH-0.3.0-rc.4-UPGRADE.md`。