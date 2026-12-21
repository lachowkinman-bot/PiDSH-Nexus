## 4.0.0-dev12（DSH 0.3.0-rc.4）

- [x] 唯一 runtime 锁、npm integrity、Node/pnpm/Cordis/Schemastery 与上游 commit 已固定。
- [x] 源码干净副本可获取锁定依赖并重建 runtime。
- [x] 61 个激活 bundle 的隔离冷启动无跳过/激活错误；能力矩阵 FAIL=0。
- [x] Action 响应、应用自检、工作台 UI、主壳严格清单、写 Action、交付 UI 与静态契约通过。
- [x] Tauri 原生 401 健康、watchdog 不误重启、窗口关闭清理通过。
- [ ] Windows 11 clean VM 无开发工具断网安装与完整门禁。
- [ ] Windows 10 22H2 clean VM 安装、核心旅程、升级/回滚冒烟。
- [ ] 一次性 clean VM 内实际执行物理 CUA 输入释放、UWP 过滤与缩放截图。
- [ ] 用户基于真实运行质量确认 preview 或 stable。
# Release Checklist

- [ ] 四层资源清单已生成。
- [ ] 原始方案、3.0 追溯资料和 support 归档已生成 SHA256。
- [ ] `reports/4.0/input-bom.json` 完整。
- [ ] `reports/4.0/security-scan.json` 无 secret findings。
- [ ] `reports/4.0/init.json` 通过。
- [ ] Windows 11 clean VM 运行门禁通过。
- [ ] 至少一条真实模型工作流通过。
- [ ] 用户选择模型后 `L0/L1/L2` 结果已记录。
- [ ] 插件选择、依赖和 peer 检查通过。
- [ ] 升级和回滚通过。
- [ ] 目标机开发修改、测试、重建和重新打包通过。
- [ ] Windows 10 冒烟或完整矩阵达到 preview/stable 要求。
- [ ] `releases/4.0.x/BOM.json`、`SBOM.json` 和第三方声明生成。
- [ ] 没有真实密钥、会话库、浏览器 profile 或未登记 PII。
- [ ] 用户已基于实际运行质量决定 preview 或 stable。
