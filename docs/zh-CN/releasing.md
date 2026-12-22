# 通过标签发布 XRoute

[English](../en/releasing.md) · **简体中文**

[发布工作流](../../.github/workflows/release.yml)在推送 `v` 开头的标签时运行。只有标签与 `Info.plist` 中的展示版本完全一致、更新日志存在对应章节和列表条目、测试和打包校验通过后，才会创建公开 Release。普通分支和 PR 只测试、构建和试打包。

## 准备版本

1. 更新 `Info.plist` 的展示版本和全局构建号。已分发的版本和文件名不可复用。
2. 在[英文日志](../../CHANGELOG.md)和[中文日志](../../CHANGELOG.zh-CN.md)的未发布标题下增加版本章节，遵循[版本约定](../../AGENTS.md)。工作流提取该章节作为发布说明。
3. 将两份 README 的下载链接同步更新为 `https://github.com/trymesoft/x-route/releases/download/v<版本>/XRoute-<版本>-arm64.dmg`。
4. 在 Apple 芯片 Mac 上从仓库根目录检查。试打包不会覆盖已有文件，如有同名文件可将一个空目录作为第二个参数传入。

```sh
plutil -lint Info.plist
./test.sh
./build.sh
./Tools/package.sh "v$(plutil -extract CFBundleShortVersionString raw Info.plist)"
```

## 发布与核验

合并改动并确认 main 的 CI 通过且 GitHub 提交签名为 Verified。确保本地 main 已同步、工作区干净，确认 HEAD 就是发布提交后执行以下命令。推送标签会公开发布。

```sh
tag="v$(plutil -extract CFBundleShortVersionString raw Info.plist)"
git tag -s "$tag" -m "XRoute ${tag#v}"
git verify-tag "$tag"
git push origin "refs/tags/$tag"
```

在 [Actions](https://github.com/trymesoft/x-route/actions/workflows/release.yml) 确认发布完成。构建任务仅有读取权限，发布任务通过内置 GitHub 令牌写入 Release。当前使用临时签名，未配置 Developer ID 和 Apple 公证。

```sh
verify_dir=$(mktemp -d)
gh release download "$tag" --dir "$verify_dir" --pattern '*.dmg*'
(cd "$verify_dir" && shasum -a 256 -c ./*.sha256)
```

检查 README 下载入口和 Release 附件。若上传中断，先检查是否已有草稿或公开版本，避免重复发布。不要覆盖已公开的二进制文件。

## 历史版本

[1.2 至 1.7.1](https://github.com/trymesoft/x-route/releases/tag/archive-1.2-1.7.1) 共用归档标签，只保留更新日志和原始安装包。[1.8](https://github.com/trymesoft/x-route/releases/tag/v1.8) 为原始分发包。两个 Release 均附带 `SHA256SUMS`，下载同一 Release 的所有文件后可运行 `shasum -a 256 -c SHA256SUMS`。
