# Universal Workbench 4.0

这是一个可复制到 Windows 10/11 x64 目标机的独立工作台方案目录。它同时面向运行和继续开发，不依赖同级目录或开发机全局缓存。

## 快速入口

```powershell
# 1. 读取共同目标
Get-Content .\GOAL-PACK-4.0.md

# 2. 初始化隔离数据和 DSH profile
powershell -ExecutionPolicy Bypass -File .\scripts\4.0-init.ps1

# 3. 运行验证并生成机器证据
powershell -ExecutionPolicy Bypass -File .\scripts\4.0-verify.ps1

# 4. 配置用户选择的模型
Copy-Item .\config\model-provider.example.json .\config\model-provider.json
$env:WORKBENCH_MODEL_API_KEY = '<user-supplied>'
node .\tools\model-adapter\cli.mjs --probe
```

## 目录

- `GOAL-PACK-4.0.md`：总目标、阶段、四层包和门禁。
- `agent-task-pack.md`：目标机 agent 的首批任务。
- `RESOURCE_CHECKLIST.md`：资源、模型、凭据和工具清单。
- `config/`：模型和路径配置模板。
- `manifests/`：包边界、模型契约和发布门槛。
- `packs/`：运行、源码、代理和 support 源材料层。
- `scripts/`：初始化、验证、打包和恢复脚本。
- `reports/4.0/`：机器可读验收证据。
- `docs/4.0/STATUS.md`：当前已验证和未验证边界。

## 安全

不要复制 `.env`、API Key、OAuth token、会话库或浏览器 profile。目标机用户自行配置模型凭据。
