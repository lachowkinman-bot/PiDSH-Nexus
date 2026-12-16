# Runtime Pack

运行层包含 `offline/`、`offline-3.0/` 和 `installer-output/`。它只负责安装、启动和运行 Demo，不负责全量安装可选插件。

硬要求：

- 断网安装和启动可完成。
- 程序文件与用户数据分离。
- 安装、升级和回滚可独立验证。
