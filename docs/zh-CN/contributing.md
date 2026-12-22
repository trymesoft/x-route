# 参与 XRoute 开发

[English](../../CONTRIBUTING.md) · **简体中文**

反馈问题前请搜索已有 Issue。描述 macOS 和 XRoute 版本、网卡类型、断开策略、复现步骤及预期结果。截图和日志请替换真实域名、地址、网络服务名称和用户名。涉及权限或隐私的问题请走[安全报告流程](security.md)。

## 从哪里开始

| 目录 | 职责 |
| --- | --- |
| [Sources/App](../../Sources/App) | 主窗口、菜单栏、配置和流量统计 |
| [Sources/Helper](../../Sources/Helper) | 管理员助手、路由和代理例外 |
| [Sources/Shared](../../Sources/Shared) | 两端共用的请求、配置和校验逻辑 |
| [Resources](../../Resources) | 简体中文翻译和系统权限说明 |
| [Tests](../../Tests) | 回归测试和界面专项检查 |
| [Tools](../../Tools) | 应用图标、打包和双语发布说明 |

在 macOS 上准备 Swift 6.2 和 Command Line Tools。从仓库根目录运行以下命令。

```sh
plutil -lint Info.plist
./test.sh
./build.sh
```

## 提交 Pull Request

1. 每次聚焦一项改动，沿用两空格缩进和中英文界面提示。新增源文件时同步检查编译脚本和[专项检查命令](development.md)。
2. 为行为变化补充回归测试。修改共享请求时检查两端的编码、解码和错误处理。修改会话逻辑时覆盖启动失败回滚、断网、恢复和退出，保留已有路由和代理例外。
3. 常规验证无需管理员权限。真实分流会改变系统网络，请勿在 CI 中启动。界面变化请附脱敏截图。
4. 用户可见的变化写入[更新日志](../../CHANGELOG.zh-CN.md)的「未发布」，暂时保留现有版本号和下载链接。发布步骤见[维护指南](../../AGENTS.md)。
5. 使用英文 Conventional Commits 标题并签名提交。在 PR 中说明动机、验证结果及尚未覆盖的场景。请确认有权按项目的 [MIT 许可证](../../LICENSE)提交相关代码和素材。
