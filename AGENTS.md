# XRoute 开发指南

XRoute 是 macOS 14+ 的 IPv4 分流应用。使用 Xcode Command Line Tools、Swift 6.2 和 macOS SDK，无第三方依赖。所有命令从仓库根目录运行。

## 更新日志与版本号

接手时先读 `CHANGELOG.md` 的「未发布」和最近版本，再核对根目录 `Info.plist`、README 顶部下载链接和 GitHub Releases 中的对应安装包。若不一致，检查包内版本和实际功能，区分待发布改动与遗漏的文档。不要仅凭文件时间推断发布日期。

### 日常开发

- 新增功能、行为变化和用户可见的修复随改动写入「未发布」。每条说明用户能看到的结果，必要时写出入口。涉及配置迁移、默认值或手动操作时单列 **升级提醒**。
- 保留其他任务已有的条目，合并同一变化的重复描述。纯文档、测试、内部重构通常无需记入日志。日常编译不递增版本号，不改下载链接。
- 仅在准备发布或明确要求改版本时更新根目录 `Info.plist`。主窗口从应用包读取版本，`build.sh` 会复制该文件。`Core.swift` 的 `interfaceVersion` 用于配置迁移，独立于应用版本。

### 选择版本

- `CFBundleShortVersionString` 是展示版本。沿用历史格式，补丁为零时省略末尾的零。以 1.7 为例，兼容修复用 1.7.1，兼容新功能用 1.8，不兼容变化用 2.0。多项改动按影响最大的选一次。
- `CFBundleVersion` 是全局递增的整数。每个新的分发构建在上一构建号上加 1，跨版本不重置。同一展示版本重新出包也要递增。保留已分发的安装包，若需替换公开下载的二进制，使用新的展示版本和文件名。

### 发布核对

1. 确定本次包含的改动，更新两个版本字段，运行 `plutil -lint Info.plist`、`./test.sh` 和 `./build.sh`，按下文补充专项检查。
2. `build.sh` 只生成应用。使用 `./Tools/package.sh "v$(plutil -extract CFBundleShortVersionString raw Info.plist)"` 试打包。脚本只读挂载并核对版本、架构、签名、安装说明和 Applications 链接。`dist/` 仅供本地使用，不得加入 Git。
3. 将本次交付的条目移到「未发布」下方的新章节，格式为 `## 1.7.1 · 简短摘要（YYYY-MM-DD）`。使用实际发布日期，保留「未发布」标题、注释及尚未交付的条目。历史版本缺少可靠日期时留空。
4. 同步 README 下载文字、GitHub Releases 链接和受影响的使用说明。按 [发布指南](docs/releasing.md) 推送版本标签，确认 Actions 成功、下载链接有效且 SHA-256 匹配。不要移动已发布的标签。

## 代码与构建

- `Sources/Shared/Core.swift` 由主应用和管理员助手共享。修改请求结构或校验逻辑时，同时检查两端的编码、解码和错误处理。
- 主应用入口在 `Sources/App/App.swift`。状态和流量统计分别见 `Model.swift`、`Traffic.swift`。主窗口和菜单栏分别从 `Home.swift`、`MenuBar.swift` 入手。
- 管理员助手 `RouteSession` 的入口在 `Sources/Helper/Helper.swift`。路由和代理例外逻辑分别在 `Routes.swift` 和 `Proxy.swift`。
- 脚本直接调用 `swiftc`，逐个列出源文件。新增或移动文件时，检查 `build.sh`、`test.sh`、`Tests/Dock.sh` 和 `docs/development.md` 中相关的编译命令。
- 沿用 Swift 源码的两空格缩进和中文用户提示。修改源文件，避免直接编辑 `.build/` 中的生成物。

## 网络变更

- 保留系统默认路由和已有的更具体路由。测试临时路由时查询具体目标地址。
- 代理例外需与已有配置合并，退出时只移除本次新增项。修改会话逻辑时覆盖启动失败回滚、断网回退、恢复和正常退出。
- 常规验证使用测试和只读查询。开启真实分流会以管理员权限更改本机网络。分享截图或日志前遮盖本机网络信息。

## 验证

- `./test.sh` 运行 `Tests/Test.swift` 和 `Tests/TrafficChecks.swift`。按变更内容在对应测试中补充回归用例。
- `./build.sh` 编译两个可执行文件，生成并验证临时签名的 `.build/XRoute.app`。常规测试未编译完整界面和助手入口，修改这些代码后运行构建。
- Dock 或窗口生命周期变更运行 `./Tests/Dock.sh`。其他专项检查的命令见 `docs/development.md`。菜单栏用 `Tests/Menu.swift`，四页浅色和深色外观用 `Tests/Render.swift`，输出在 `.build/themes/`。
- `Tests/Smoke.swift` 只读检查路由与预览，需要两张网卡均在线。
