# Support Source Pack

本层保存完整的 `support-source-pack.7z`。归档内的顶层目录为 `Pi_DSH_support/`，包含 `dsh-plugins/` 和 `pi-packages/`。默认不解压、不安装；安装器根据 `selection.lock` 只提取用户需要的插件。

```powershell
# 查看归档
7z l .\support-source-pack.7z

# 按选择解压单个插件
powershell -ExecutionPolicy Bypass -File ..\..\scripts\4.0-materialize-support.ps1 -Plugin "plugin-id"

# 仅开发/审计时解压全部资源
powershell -ExecutionPolicy Bypass -File ..\..\scripts\4.0-materialize-support.ps1 -All
```
