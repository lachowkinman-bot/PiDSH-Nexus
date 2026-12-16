# Model Adapter

目标机用户自行选择模型。适配器不绑定供应商，也不读取或保存真实密钥。

## 支持路径

- `openai-compatible`：标准 chat completions 端点。
- `dsh-native`：通过 `dsh exec` 调用本机 DSH provider。
- `offline`：无模型调用，仅用于离线基线。

## 配置

复制以下任一模板为 `config/model-provider.json`：

- `config/model-provider.example.json`
- `config/model-provider.dsh.example.json`
- `config/model-provider.offline.example.json`

API Key 只通过 `apiKeyEnv` 指定的环境变量注入。

## 探测

```powershell
node tools/model-adapter/cli.mjs --probe --deep-tools --out reports/4.0/model-capability.json
```

`L0` 表示文本输出，`L1` 表示模型标识和 usage，`L2` 表示工具调用。需要写文件或执行动作的工作流必须要求 `L2`。
