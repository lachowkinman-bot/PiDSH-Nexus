# Session Index

> 用途：把 Universal Workbench 3.0 期间的关键决策转成 4.0 可移植输入。  
> 权威源：`docs/retro/RETRO-PRD.md`、`docs/retro/adr/`、`progress.md`、`reports/`、`manifests/`。  
> 原始 ZCode SQLite 不进入 4.0 资源包，只作为本机取证来源。

## 1. 输入来源

| 来源 | 路径 | 4.0 处理 |
|---|---|---|
| 追溯 PRD | `docs/retro/RETRO-PRD.md` | 只读输入 |
| ADR 集 | `docs/retro/adr/ADR-0001..0014` | 决策索引 |
| 3.0 进度 | 根级历史文件 | 只读输入 |
| 运行证据 | `reports/` | 作为事实引用，不复制明文凭据 |
| 包清单 | `manifests/` | 生成 4.0 包清单和选择目录 |
| ZCode 会话库 | 本机 `db.sqlite` | 排除；只保留派生结论和证据路径 |

## 2. 决策索引

| ID | 决策 | 4.0 处理 |
|---|---|---|
| ADR-0001 | 底座选型 pi + dsh | 保留，但模型适配层允许用户选择 provider/model |
| ADR-0002 | 插件化原生定制 | 保留；新增 overlay 和 selection lock |
| ADR-0003 | dsh 引擎版本重锁 | 保留锁定、增加兼容探测 |
| ADR-0004 | 资源三层边界 | 扩展为 runtime/source/agent/support-source 四层 |
| ADR-0005 | 桌面形态 D1/D2 | 保留 Windows 交付；Win10/11 分层验证 |
| ADR-0006 | UI 形态为独立单页应用 | 保留 app.html 与壳内入口双层 |
| ADR-0007 | 域模型唯一真相源 | 保留 manifest 校验 |
| ADR-0008 | 安全边界 | 保留 127.0.0.1、脱敏、最小权限 |
| ADR-0009 | 判据体系 | 改为机器可读 JSON，缺字段即 FAIL |
| ADR-0010 | U19 交付阻断 | 保留；preview/stable 只能由用户在有硬门禁结果后选择 |
| ADR-0011 | 凭据治理 | 保留；模型密钥由目标机环境注入 |
| ADR-0012 | 安装模型与离线打包 | 扩展为程序/数据分离、版本化并存、回滚 |
| ADR-0013 | profile 依赖治理 | 保留；插件选择前强制依赖和 peer 检查 |
| ADR-0014 | 引擎整合与降级标注 | 改为 adapter-first，离线和在线门禁分离 |

## 3. 3.0 已验证接口

以下接口在 4.0 中保持兼容：

- DSH 版本下限与 profile 入口。
- `/workbench/api/app-page`。
- `engine.run` 审计事件。
- `templates/skills-domain/<domain>/SKILL-<skill>.md` 技能文件约定。
- `manifests/domain-model/` 域模型输入。
- `templates/workspace/{data,audit,deliverables,config/system/preset-state}` 数据结构。

任何接口变更必须写明迁移和回滚路径。

## 4. 已否决或被限制的方案

| 方案 | 状态 | 理由 |
|---|---|---|
| 将全部 179 包视为全量可用 | 否决 | 3.0 报告显示 catalog 存在安装差异和豁免 |
| 把 SQLite 会话库复制到目标机 | 否决 | 体积大，且曾发现历史明文密钥 |
| 将模型固定为 `deepseek-flash` | 4.0 否决 | 用户要求自选 provider/model |
| 绑定开发机绝对路径 | 否决 | 目标机无法保证路径存在 |
| 默认安装全部 support 插件 | 否决 | 体积、peer 冲突和启动风险 |
| 用文件存在或 HTTP 可达冒充完整可用 | 否决 | 语义升级会制造假通过 |

## 5. 4.0 新增公开决策

| ID | 决策 |
|---|---|
| 4.0-D01 | 方案根目录可复制到目标机，所有资源独立存放 |
| 4.0-D02 | `Pi_DSH_support` 完整进入 `support-source-pack.7z`，默认不解压、不安装 |
| 4.0-D03 | 原始会话证据只以派生索引和哈希清单进入包 |
| 4.0-D04 | 模型由目标机用户选择，支持 OpenAI-compatible 与 DSH native |
| 4.0-D05 | 模型能力分为 L0/L1/L2，能力不足按功能阻断 |
| 4.0-D06 | 程序与数据分目录，版本化并存和回滚 |
| 4.0-D07 | clean VM 与机器可读证据是发布前置条件 |
| 4.0-D08 | stable 需要 Windows 10/11 双系统完整门禁 |

## 6. 未知项

- 原始 ZCode 会话库中可能仍有未抽取的历史决策。4.0 不依赖该库运行；新增发现必须登记后再更新本索引。
- 不同模型供应商的 `L1/L2` 能力不能由模型名推断，必须由 adapter probe 实测。
- 第三方插件许可证和再分发条件必须逐包核验，不能从目录名推断。
