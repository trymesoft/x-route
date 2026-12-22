# XRoute

**English** · [简体中文](README.zh-CN.md)

XRoute is a macOS menu bar app for using two network interfaces at once. Browse the web over Wi-Fi while reaching internal services over Ethernet. Choose which IPv4 addresses, subnets and domains should use your local network.

[Download XRoute 1.9](https://github.com/trymesoft/x-route/releases/download/v1.9/XRoute-1.9-arm64.dmg) for Apple silicon, macOS 14 or later · [All releases](https://github.com/trymesoft/x-route/releases) · [Changelog](CHANGELOG.md)

## Get started

1. Open the DMG and drag XRoute into Applications. The app is ad hoc signed and has not been notarized by Apple. You can also build it locally.
2. Open **Settings**. Choose separate WAN and LAN interfaces with non-overlapping subnets. By default, XRoute prefers Wi-Fi for the internet and Ethernet for the LAN.
3. Add internal destinations in **Rules**. In **Overview**, select **Start Routing**. Review the gateways and rules before granting administrator access.
4. Enter a destination in **Route Check** to compare the current and expected interfaces. Closing the window leaves routing active. Use the menu bar to stop routing or quit.

**Language** — Choose Follow System, English or 简体中文 in **Settings → Language**. Changes take effect immediately without interrupting routing.

**Network changes** — The helper installs temporary IPv4 routes and updates local proxy exceptions when needed. If the WAN interface disconnects, XRoute uses the LAN until the WAN returns by default. Quitting normally removes the changes. IPv6 stays under macOS control.

The [user guide](docs/en/usage.md) covers fallback policies, DNS, proxies, traffic statistics, themes and removal.

## Build from source

Use macOS 14 or later with Xcode Command Line Tools, Swift 6.2 and the macOS SDK. No third-party dependencies are required.

```sh
./test.sh
./build.sh
open .build/XRoute.app
```

## Contribute

See the [contribution guide](CONTRIBUTING.md), [build and test instructions](docs/en/development.md) and [release process](docs/en/releasing.md). Reports in English and Chinese are welcome. Please [report security issues privately](SECURITY.md).

## License

XRoute is available under the [MIT License](LICENSE).
