# PiDSH Nexus 4.0.0-dev12（Universal Workbench）

Windows 10 22H2 / Windows 11 x64 单机离线优先企业工作台与代理环境：**Tauri 2 原生壳 + DeepSeek Harness `0.3.0-rc.4` + `workbench-ui-plugin` + 本地业务域、工作流、交付物与 Action 契约**。

> 当前候选：`4.0.0-dev12`，GitHub 发布通道为预发布 `v4.0.0-dev12`，不宣称 stable。Windows 10/11 clean VM 与一次性 VM 内的物理 CUA 输入验收仍未完成；本机、隔离运行和源码重建证据见 [`reports/4.0/dev12-acceptance.json`](reports/4.0/dev12-acceptance.json)。

## 1. 锁定基线

| 组件 | 锁定值 |
|---|---|
| DeepSeek Harness | `@deepseek-ai/dsh@0.3.0-rc.4` |
| 上游标签 / 提交 | `dsh-v0.3.0-rc.4` / `22a53e17f6b4c38096bfa655da76c46f2f9887b3` |
| Cordis / Schemastery | `4.2.1` / `3.20.1` |
| Node / pnpm | `26.15.0` / `10.32.1` |
| 工作台 UI 插件 | `@workbench/client-ui@4.0.0`，DSH engines `>=0.3.0-rc.2 <0.4.0-0` |
| 激活 bundles | 61 |
| 外部阻断能力 | 17 项，缺少用户凭据或服务时返回明确不可用状态 |

唯一事实源是 [`manifests/runtime-upgrade.lock.json`](manifests/runtime-upgrade.lock.json)。它锁定上游提交、npm integrity、DSH tarball SHA-256、Node/pnpm、runtime 清单、冻结 pnpm 锁和离线依赖；Tauri、构建脚本与验收脚本都读取它，不再维护源码与应用安装态两套版本。 当前本机安装态为遵守 clean VM 门禁仍保留 DSH `0.3.0-rc.2` 回滚点，dev12 交付物已验证但未切换当前安装。

## 2. 源码包复现（只需下载源码）

GitHub 源码包包含源码、契约、脚本、文档和验收证据，不包含大体积 runtime、Node 与安装器。源码路径允许联网取得**公开且按哈希锁定**的依赖，不需要全局安装 Node、pnpm、Git、Rust 或 Inno Setup：

```powershell
# 解压 PiDSH-Nexus-4.0.0-dev12-source.zip 后，在源码根目录执行
powershell -ExecutionPolicy Bypass -File .\scripts\4.0-bootstrap-source.ps1

$qa = Join-Path $env:TEMP 'PiDSH-Nexus-4.0-dev12-qa'
powershell -ExecutionPolicy Bypass -File .\scripts\4.0-init.ps1 -DataRoot $qa -OfflineQa
powershell -ExecutionPolicy Bypass -File .\scripts\4.0-smoke-runtime.ps1 -DataRoot $qa -Port 3098
powershell -ExecutionPolicy Bypass -File .\scripts\4.0-verify.ps1 -DataRoot $qa -SkipRuntimeInstall -SourceOnly -RuntimeSmoke
```

`4.0-bootstrap-source.ps1` 会：

1. 下载并校验 Node `26.15.0` 与 pnpm `10.32.1`；
2. 读取 `manifests/runtime-offline-dependencies.json`，下载并校验 runtime 所需的 24 个公开 npm tarball；
3. 使用 `templates/runtime/runtime-web.pnpm-lock.yaml` 冻结安装全部依赖；
4. 生成 `offline-3.0/runtime-web.zip` 与 `reports/4.0/source-reproduction.json`。

完成后初始化、启动和本地验证不再需要网络。真实模型、Lark/IM 与付费图片服务仍需要用户自行提供凭据，不属于离线基线。源码干净副本重建已实测通过；跨机器压缩时间戳可能不同，因此以 `build_id`、锁定依赖、清单和功能验收为准，不要求 ZIP 字节级一致。

## 3. 完整离线交付包

完全断网的 Windows 10/11 目标机应使用 GitHub Release `v4.0.0-dev12` 的完整资产，而不是只复制 GitHub 源码 zip。发布资产包括：

- `PiDSH-Nexus-4.0.0-dev12-source.zip`：源码、契约、脚本与脱敏证据；
- **离线基线**：安装器 + 离线 runtime + 证据/SBOM/BOM/许可证声明/校验和构成完整离线资产集，不重复封装第二份同内容大压缩包；
- `UniversalWorkbench-Setup-4.0.0-dev12.exe`；
- `PiDSH-Nexus-4.0.0-dev12-runtime-web.zip`；
- `PiDSH-Nexus-4.0.0-dev12-evidence.zip`；
- `BOM.json`、`SBOM.json`、`SHA256SUMS.txt`、`THIRD_PARTY_NOTICES.md`；
- 可选 `support-source-pack` 源材料不随 GitHub Release 分发（体积超过单资产限制且不是离线运行必需），由独立交付介质提供。

校验并安装：

```powershell
Get-FileHash -Algorithm SHA256 .\UniversalWorkbench-Setup-4.0.0-dev12.exe
.\UniversalWorkbench-Setup-4.0.0-dev12.exe
```

默认安装到 `%LOCALAPPDATA%\Programs\UniversalWorkbench`，无需管理员权限。应用关闭后会清理其 DSH 子进程树；再次验证原生壳可执行：

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\verify-tauri-native.ps1 `
  -InstallDir "$env:LOCALAPPDATA\Programs\UniversalWorkbench"
```

DSH `0.3.0-rc.4` 每次启动生成独立 token。未认证请求 `/workbench/api/runtime-status` 返回 **401 是健康状态**；token URL 只写入本机 `.dsh-home/logs/tauri-web.log`，不得复制到 Issue、README 或普通终端日志。

## 4. 兼容、CUA 与 Action 约定

- **CUA**：跟随上游 rc.3/rc.4 默认启用，保留首次使用说明、应用授权与操作确认。第三方 `dsh-computer-use@0.3.1` 不激活，避免两套桌面控制实现并存。物理输入释放、UWP 过滤和缩放截图仍需在一次性 clean VM 中最终复验。
- **Bash**：执行契约允许省略 `description`；显式传入空字符串仍报校验错误。工作台本地 Action 不依赖该可选字段。
- **Action 响应**：成功响应保持原实例外壳；失败响应统一为 `{ ok:false, status, code, error, action, retryable }`。`ACTION_REJECTED`、`ACTION_CANCELLED`、`ACTION_TIMEOUT`、`ACTION_UNAVAILABLE`、`ACTION_FAILED` 不会把拒绝、取消、超时或依赖缺失伪装成成功；错误文本会脱敏 token、Bearer、API key 与密码。
- **默认运行集**：`billion-context@0.1.219` 未验证 DSH 0.3 且产生 bili 代理循环失败，不默认激活；`agy-staff` 缺少外部 `agy` CLI 且需 Git 依赖，不进入离线集；`dsh-notifier@0.13.1` 只声明旧版兼容，标记为可选不可用。对应能力由内置 compaction、CUA、continuable subagent、插件市场与通知替代路径承担。
- **版本豁免**：只保留 `dsh-github-intelligence@2.9.0` 对 `0.3.0-rc.4` 的精确版本豁免；不使用宽范围版本放行。

## 5. 验收与证据

`reports/4.0/` 中的机器可读 JSON 是事实源，Markdown 只做汇总。2026-12-21 的本机/隔离结果：

| 门禁 | 结果 |
|---|---:|
| runtime 锁、哈希与离线依赖 | 24/24 PASS |
| 干净源码副本重建 runtime | PASS |
| 离线初始化与认证 app-page | PASS，61 bundles |
| `verify-app.mjs` | 45/45 PASS |
| `verify-workbench-ui-v4.mjs` | 43/43 PASS |
| Action 响应契约 | 12/12 PASS |
| 主壳严格模块/控件清单 | 105/105 PASS，11 模块，1156 控件，unknown=0 |
| 主壳写 Action | 16/16 PASS |
| 跨域交付 UI | 23/23 PASS |
| workflow contracts / delivery | 549/549 / 546/546 PASS |
| delivery matrix | 117/117 PASS，91 产物 |
| runtime capabilities | local=153，blocked=17，n/a=37，fail=0 |
| Tauri 原生启动、401、watchdog、关闭回收 | 5/5 PASS |

不能由单机测试替代的 clean VM 项仍是发布阻断：Windows 11/Windows 10 22H2 无开发工具 clean VM 完整矩阵、断网安装、物理 CUA 输入测试、Windows 10 升级回滚冒烟及用户质量确认。完整门禁定义见 [`docs/4.0/CLEAN-VM-RUNBOOK.md`](docs/4.0/CLEAN-VM-RUNBOOK.md) 与 [`docs/4.0/RELEASE-CHECKLIST.md`](docs/4.0/RELEASE-CHECKLIST.md)。

## 6. 安全与数据边界

- 真实 `.env`、API Key、OAuth Token、Cookie、会话库、浏览器 profile、`config/model-provider.json` 与未脱敏业务数据从不进入仓库、发布包或证据。
- 验收只使用独立 `OfflineQa` 数据根与隔离工作区；模型凭据环境变量在离线验收子进程中显式移除，并设置模型桩，不发起外部模型请求。
- 证据脚本会替换用户路径、临时 QA 路径、token、Cookie 与 Bearer；提交前仍应运行 `scripts/4.0-scan-secrets.mjs`。
- DSH 与工作台服务默认只绑定 `127.0.0.1`。不得在未增加认证的情况下改为局域网监听。
- 第三方插件与依赖许可不统一；再分发或商用前核对 `LICENSE`、`NOTICE`、第三方声明与 SBOM。

## 7. 开发重建

修改源码后先运行相关验证脚本。重建离线 runtime：

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\build-runtime-bundle.ps1
```

重建 Tauri 壳与安装器需要 Rust 与 Inno Setup：

```powershell
cargo build --release --locked --manifest-path .\src-tauri\Cargo.toml
& 'C:\Program Files (x86)\Inno Setup 6\ISCC.exe' .\scripts\installer\win\setup.iss
```

升级与兼容设计、排除项及待办见 [`docs/4.0/DSH-0.3.0-rc.4-UPGRADE.md`](docs/4.0/DSH-0.3.0-rc.4-UPGRADE.md)。