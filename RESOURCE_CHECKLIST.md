# Universal Workbench 4.0 资源清单

## 0. 目标环境

- Windows 10 22H2 x64 与当前受支持的 Windows 11 x64。
- 普通用户，不要求管理员权限。
- 首次安装和运行支持断网。
- 模型调用可以由用户配置为联网或本地端点。

## 1. 模型

4.0 不固定模型供应商和模型名。目标机用户必须提供：

| 字段 | 说明 | 示例 |
|---|---|---|
| `provider` | 适配器类型 | `openai-compatible`、`dsh-native`、`offline` |
| `model` | 用户选择的模型 ID | 用户填写 |
| `baseUrl` | 模型端点；本地模型也使用此字段 | 用户填写 |
| `apiKeyEnv` | 密钥环境变量名 | `WORKBENCH_MODEL_API_KEY` |
| `protocol` | 调用协议 | `openai-chat-completions` |
| `capabilities` | 声明能力 | `l0`、`l1`、`l2` |

启动后运行 `node tools/model-adapter/cli.mjs --probe`。实际模型标识和 usage 以探测 JSON 为准，不写入虚构版本号。

## 2. 凭据

| 凭据 | 引用方式 | 是否进入资源包 |
|---|---|---|
| 模型 API Key | 环境变量或 Windows 凭据管理器 | 否 |
| OAuth token | 客户端自己的授权流程 | 否 |
| 会话数据库 | 仅本机取证，不进入包 | 否 |
| 浏览器 profile | 目标机重新创建 | 否 |

禁止把实际值写入 `config/model-provider.json`、日志、报告或命令行。

## 3. 工具链

运行包应自带：

- 便携 Node。
- DSH 运行时。
- pnpm 离线 tarball。
- Windows 安装器或 runtime archive。
- 应用源码和构建所需的最小依赖。

开发包按固定版本和 SHA256 恢复：

- Git。
- pnpm。
- Rust/Tauri 与 Windows 构建工具，如目标机需要重新构建原生壳。
- Inno Setup，如目标机需要重新生成安装器。

开发工具下载完成后，构建阶段应断开网络。

## 4. 四层包

| 层 | 用途 | 默认安装 |
|---|---|---|
| `runtime-pack` | 安装、启动、运行 Demo | 是 |
| `source-pack` | 修改、测试、重建 | 开发者按需 |
| `agent-pack` | Codex 等 agent 恢复任务上下文 | 开发者按需 |
| `support-source-pack` | 可选插件离线源材料 | 否，按选择安装 |

## 5. support 源材料

- 路径：`packs/support-source-pack/support-source-pack.7z`
- 归档内路径：`Pi_DSH_support/`
- 子目录：`dsh-plugins/`、`pi-packages/`
- 目标机只安装用户在 `selection.lock` 中选择的插件。
- 每个选择项必须记录版本、依赖、许可证、大小、SHA256 和安装状态。
- peer 冲突必须在安装前失败。

## 6. 发布与证据

- 发布目录：`releases/4.0.x/`
- 稳定标识：`semver + buildId`
- 每个包：文件清单、SHA256、SBOM、许可证、恢复说明。
- 每个门禁：JSON、命令、退出码、开始和结束时间、产物路径和失败原因。
