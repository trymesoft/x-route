# 构建与检查

[English](../en/development.md) · **简体中文**

在仓库根目录使用 Bash 或 Zsh 执行。使用本机 Xcode Command Line Tools、Swift 6.2 和 macOS SDK，无第三方依赖。请先运行测试脚本，它会为后续独立测试准备双语资源。

```sh
./build.sh
./test.sh
```

仅在 Wi-Fi 和有线网卡均在线时运行以下只读检查。

```sh
swiftc Sources/Shared/{Core,Localization}.swift Sources/App/{Traffic,Model}.swift Sources/Helper/Routes.swift Tests/Smoke.swift -o .build/smoke
.build/smoke
```

构建脚本生成本机临时签名的应用。测试覆盖规则校验、代理例外合并、失败回滚、已有路由保护、自定义网卡、断开策略和回退恢复。Smoke 需要两张网卡均在线，只读查询路由与预览。Tests/Render.swift 用于检查四个主要页面。请勿公开包含本机网络信息的截图。

菜单栏界面测试使用独立进程短暂显示图标和面板，不更改现有分流状态。

```sh
swiftc Sources/Shared/{Core,Localization}.swift Sources/App/{Traffic,Model,Style,MenuBar}.swift Tests/Menu.swift -o .build/MenuSmoke
.build/MenuSmoke
```

运行 `./Tests/Dock.sh` 可用独立测试应用检查常规启动、仅菜单栏启动、最小化、关闭、重新打开和从菜单栏退出时的 Dock 行为。

运行外观测试会在独立测试进程中让同一视图依次切换浅色、深色、浅色，结果保存在 `.build/themes/` 中。它不会修改系统外观。

```sh
swiftc Sources/Shared/{Core,Localization}.swift Sources/App/{Traffic,Model,Style,SpaceCat,Universe,Home,Pages,MenuBar}.swift Tests/Render.swift -o .build/render
.build/render
.build/render --zh
```

## 发布

参阅[标签发布流程](releasing.md)。分发文件保存在 [GitHub Releases](https://github.com/trymesoft/x-route/releases)，本地 `dist/` 不纳入版本控制。
