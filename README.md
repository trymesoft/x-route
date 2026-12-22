# XRoute

XRoute 是一款 macOS 菜单栏工具，让 Mac 同时使用两张网卡。比如用 Wi-Fi 上网，用有线网卡访问公司内网。你可以按 IPv4 地址、网段或域名指定内网目标。

[下载 XRoute 1.8](https://github.com/trymesoft/x-route/releases/download/v1.8/XRoute-1.8-arm64.dmg)（Apple 芯片，macOS 14 及以上） · [历史安装包](https://github.com/trymesoft/x-route/releases/tag/archive-1.2-1.7.1) · [查看各版本更新日志](CHANGELOG.md)

## 快速开始

1. 打开 DMG，将 XRoute 拖到「应用程序」。应用使用本地临时签名，也可以从源码构建。
2. 在「网络设置」选择两张独立网卡，确认直连网段没有重叠。默认外网使用 Wi-Fi，内网使用有线网卡。
3. 在「内网规则」添加目标，点击「开启分流」。核对预览中的网关和规则后再授予管理员权限。
4. 在「路由检测」输入目标，比较当前出口和预期出口。关闭窗口后分流仍在运行，可从菜单栏停止分流或退出。

**网络影响**　管理员助手会添加临时 IPv4 路由，并按需调整本机代理例外。默认在外网网卡断开时切到内网，恢复后自动切回。正常退出会清理本次变更。IPv6 流量不在分流范围内。

详见[使用指南](docs/usage.md)，包括断网策略、DNS、代理、流量统计、外观和卸载说明。

## 从源码构建

需要 macOS 14 或更高版本、Xcode Command Line Tools、Swift 6.2 和 macOS SDK。无需第三方依赖。

```sh
./test.sh
./build.sh
open .build/XRoute.app
```

## 参与开发

- [贡献指南](CONTRIBUTING.md)介绍源码目录、修改约定和提交前检查。
- [构建与检查](docs/development.md)提供双网卡、菜单栏、Dock 和外观测试命令。
- 发现安全问题时，请按[安全报告指南](SECURITY.md)私下反馈。

## 许可证

XRoute 使用 [MIT 许可证](LICENSE)。
