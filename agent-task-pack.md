# Agent Task Pack

目标机首次加载本目录后，Agent 按以下顺序执行。

## 任务 1：环境识别

- 确认 Windows 10/11 x64。
- 确认普通用户。
- 检查 `packs/runtime-pack/`、`packs/source-pack/`、`packs/agent-pack/`、`packs/support-source-pack/` 是否存在。
- 不读取 `.env` 或凭据值。

通过标准：生成 `reports/4.0/environment.json`，包含 OS、用户权限、路径、工具版本和缺项。

## 任务 2：离线初始化

- 运行 `scripts/4.0-init.ps1`。
- 使用独立数据根，不写入源目录。
- 不要求开发机全局 Node、pnpm 或缓存。

通过标准：应用启动、主驾驶舱可见、13 域导航可用、审计目录可写。

## 任务 3：模型能力探测

- 用户选择模型并填写 `config/model-provider.json`。
- 运行 `node tools/model-adapter/cli.mjs --probe`。
- 输出 `reports/4.0/model-capability.json`。

通过标准：记录 provider、实际返回模型、usage、`L0/L1/L2` 能力和失败原因，不记录密钥。

## 任务 4：真实工作流

- 选择一条需要模型的工作流。
- 执行至少一次真实调用。
- 要求正文非空、usage 大于 0、审计含 `engine.run`、交付物落盘。

通过标准：生成 `reports/4.0/workflow-live.json`。

## 任务 5：可选插件选择

- 从 `packs/support-source-pack/` 读取插件目录。
- 只安装用户选择的插件。
- 生成 `selection.lock`。
- 先做依赖和 peer 检查。

通过标准：未选插件不安装；选中插件可加载；冲突项明确阻断。

## 任务 6：升级和回滚

- 生成测试数据。
- 安装新版本到独立目录。
- 自检后切换 `current`。
- 回滚到上一版本。

通过标准：用户数据和选择锁保留，当前版本可回退，失败切换不破坏旧版本。

## 任务 7：开发和重建

- 修改一个最小功能。
- 运行相关测试。
- 重建 runtime 和发布包。
- 重新生成 BOM 和 SHA256。

通过标准：目标机可以完成修改、验证、打包，且无需开发机缓存。

## 任务 8：发布建议

- 汇总所有 JSON 证据。
- 硬门禁失败时只输出阶段报告。
- 硬门禁通过后，向用户报告质量结论，并让用户选择 `preview` 或 `stable`。
