# Build and test

**English** · [简体中文](../zh-CN/development.md)

Run these commands from the repository root in Bash or Zsh on macOS with Xcode Command Line Tools, Swift 6.2 and the macOS SDK.

```sh
plutil -lint Info.plist
./test.sh
./build.sh
```

The tests cover validation, route protection, rollback, proxy exceptions, disconnect policies, traffic counters and localization. The test script also stages language resources in `.build/` for standalone test binaries. The build produces an ad hoc signed app and verifies its signature. Avoid sharing screenshots or logs that contain local network details.

## Read-only network smoke test

Run only with Wi-Fi and Ethernet online. This queries routes and checks the startup preview.

```sh
swiftc Sources/Shared/{Core,Localization}.swift Sources/App/{Traffic,Model}.swift Sources/Helper/Routes.swift Tests/Smoke.swift -o .build/smoke
.build/smoke
```

## Menu bar and window lifecycle

The menu test briefly shows an independent status item and panel. The Dock test uses a separate app to exercise both launch modes, switching languages, minimizing, closing, reopening and quitting.

```sh
swiftc Sources/Shared/{Core,Localization}.swift Sources/App/{Traffic,Model,Style,MenuBar}.swift Tests/Menu.swift -o .build/MenuSmoke
.build/MenuSmoke
./Tests/Dock.sh
```

## Appearance and localization

Run both languages. The test changes appearance in its own process, leaving system preferences untouched. Inspect `.build/themes/en/` and `.build/themes/zh-Hans/` for clipping, untranslated strings and contrast.

```sh
swiftc Sources/Shared/{Core,Localization}.swift Sources/App/{Traffic,Model,Style,SpaceCat,Universe,Home,Pages,MenuBar}.swift Tests/Render.swift -o .build/render
.build/render
.build/render --zh
```

See [Releasing XRoute](releasing.md) for distribution.
