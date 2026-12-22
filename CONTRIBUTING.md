# Contributing to XRoute

**English** · [简体中文](docs/zh-CN/contributing.md)

We welcome issues and pull requests in English or Chinese. Search existing issues first. Include the macOS and XRoute versions, interface types, disconnect policy, steps and expected behavior. Remove real addresses, hostnames, usernames and service names from logs and screenshots. [Report security issues privately](SECURITY.md).

## Find the relevant code

| Directory | Purpose |
| --- | --- |
| [Sources/App](Sources/App) | Windows, menu bar, preferences and traffic |
| [Sources/Helper](Sources/Helper) | Privileged session, routes and proxy exceptions |
| [Sources/Shared](Sources/Shared) | Requests, validation, configuration and language selection |
| [Resources](Resources) | Simplified Chinese translations and localized macOS permission descriptions |
| [Tests](Tests) | Regression and UI checks |
| [Tools](Tools) | Icon generation, packaging and release notes |

## Submit a change

1. Keep changes focused. Use two-space Swift indentation and English comments. Update explicit source lists when adding files.
2. Wrap app text in `L("English text")` and add the matching key to [Localizable.strings](Resources/zh-Hans.lproj/Localizable.strings). Keep placeholders in order. Use stable identifiers for configuration. Update both languages in affected documentation.
3. Add regression tests. Check both ends of any request change. Cover startup rollback, fallback, recovery and exit for session changes. Preserve existing routes and proxy exceptions.
4. Run the [build and tests](docs/en/development.md). Never start privileged routing in CI. Include redacted screenshots for interface changes.
5. Record visible changes under [Unreleased](CHANGELOG.md) and [未发布](CHANGELOG.zh-CN.md). Keep versions and download links unchanged until release.
6. Use signed commits with English Conventional Commit subjects. Describe intent, tests and remaining gaps in the PR. Only submit material you can distribute under the [MIT License](LICENSE).
