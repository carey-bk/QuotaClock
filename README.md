<div align="center">

<img src="Assets/QuotaClock.xcassets/AppIconSilver.appiconset/icon-256.png" alt="QuotaClock" width="112">

# QuotaClock

**Your AI limits, at a glance.**<br>
**AI 额度，一眼掌握。**

[![Release](https://img.shields.io/github/v/release/carey-bk/QuotaClock?label=release&color=555)](https://github.com/carey-bk/QuotaClock/releases/latest)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-555)](#install)
[![MIT](https://img.shields.io/badge/license-MIT-555)](LICENSE)

[English](#english) · [简体中文](#简体中文) · [繁體中文](docs/README.zh-Hant.md)

[**Download / 下载**](https://github.com/carey-bk/QuotaClock/releases/latest) · [Website / 官网](https://carey-bk.github.io/QuotaClock/) · [Docs / 文档](docs/README.md)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/overview-dark-en.webp">
  <img src="docs/images/overview-en.webp" alt="Overview of QuotaClock with usage, quota cycles, daily activity and top models" width="860">
</picture>

</div>

## English

QuotaClock is a native macOS app that shows how much is left of your AI subscriptions and API balances, and when it resets. Look at it in the menu bar, on the desktop, in a screen saver, or in one window with everything.

### What it shows

- **Every quota on one timeline.** Past use, what is left now, and the coming resets of all accounts side by side. Drag and zoom it, or point at a cycle for details.
- **Tokens and their API value** for today, 7 or 30 days, with daily activity and the models you use most.
- **A page for each source:** the current cycle against earlier ones, usage by model, and reset credits with their expiry dates. API balances show daily spending and top-ups.

<div align="center"><img src="docs/images/source-en.webp" alt="Page of a Codex account with its current and earlier cycles" width="760"></div>

### Where you see it

**Menu bar.** All accounts in one panel with a countdown to each reset. Open a row for details, or switch the Codex account from there.

<div align="center"><img src="docs/images/menu-en.webp" alt="Three states of the menu bar panel" width="860"></div>

**Widgets and screen saver.** Desktop widgets in three sizes, and a full-screen saver with a clock.

<table><tr>
<td width="54%"><img src="docs/images/widgets-en.webp" alt="Desktop widgets with quotas and tokens" width="100%"></td>
<td width="46%"><img src="docs/images/saver-en.webp" alt="Screen saver with quotas and a clock" width="100%"></td>
</tr></table>

### Services

| Service | What is read |
| --- | --- |
| Codex | Quotas of several accounts, usage, reset credits; switching between accounts |
| Claude | Subscription quotas from the Desktop or Claude Code login; tokens from the Code logs on this Mac |
| Antigravity | Model quotas of the app signed in on this Mac |
| Gemini app | Limits, after signing in to Google inside QuotaClock |
| DeepSeek, Kimi, GLM and others | API balances or plan quotas |
| 119 optional integrations | Through the bundled [CodexBar](docs/integrations/CODEXBAR_ENGINE.md) engine. Each needs its own login or key, and not every one was tested with a real account |

### Install

1. Download the DMG from [Releases](https://github.com/carey-bk/QuotaClock/releases/latest) and drag QuotaClock to Applications.
2. Open it and connect your services in the setup guide.
3. Optional: add widgets with **Edit Widgets**, and install the screen saver under **Settings → Widgets and Screen Saver**.

Requires macOS 14 or later, on Apple Silicon or Intel. The app is signed with a Developer ID and notarized by Apple. It looks for updates once a day and downloads only after you confirm.

### Good to know

- **Your data stays on this Mac.** Histories are stored locally and saved logins are kept in the macOS Keychain. QuotaClock asks the services you connect for their figures.
- **Amounts of money are estimates** at API prices, not a bill. They count the logs on this Mac.
- **Claude tokens cover Code only,** not ordinary chats in Claude Desktop.
- **Switching a Codex account restarts Codex** and interrupts running tasks. Finish them first.

More in the [full description](docs/README.en.md), [Claude integration](docs/CLAUDE_SUBSCRIPTIONS.md) and [resource use](docs/RESOURCE_USE.md).

<br>

## 简体中文

QuotaClock 是一款原生 macOS 应用，告诉你各家 AI 订阅和 API 余额还剩多少、什么时候重置。可以在菜单栏、桌面小组件和屏保里看，也可以打开主窗口看全部。

<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/overview-dark-zh.webp">
  <img src="docs/images/overview-zh.webp" alt="QuotaClock 总览页：用量、额度周期、每日活动和常用模型" width="860">
</picture>

</div>

### 能看到什么

- **所有额度在同一条时间轴上。** 各账户用了多少、现在剩多少、下次何时重置，并排对照。可以拖动和缩放，指向某个周期会显示详情。
- **Token 和 API 等效金额：** 今天、近 7 天或近 30 天，还有每日活动和常用模型。
- **每个来源都有自己的页面：** 本轮与历次周期对比、各模型用量、重置卡和到期时间。API 余额会显示每日花费和充值。

<div align="center"><img src="docs/images/source-zh.webp" alt="Codex 账户页面：本轮与历次周期" width="760"></div>

### 在哪里看

**菜单栏。** 所有账户在一个面板里，并显示重置倒计时。点开一行看详情，也可以直接切换 Codex 账户。

<div align="center"><img src="docs/images/menu-zh.webp" alt="菜单栏面板的三种状态" width="860"></div>

**小组件和屏保。** 桌面小组件有三种尺寸；屏保铺满全屏，带时钟。

<table><tr>
<td width="54%"><img src="docs/images/widgets-zh.webp" alt="显示额度和 Token 的桌面小组件" width="100%"></td>
<td width="46%"><img src="docs/images/saver-zh.webp" alt="显示额度和时钟的屏保" width="100%"></td>
</tr></table>

### 支持的服务

| 服务 | 读取内容 |
| --- | --- |
| Codex | 多个账户的额度、用量和重置卡；可以切换账户 |
| Claude | 通过 Desktop 或 Claude Code 的登录读取订阅额度；Token 来自本机的 Code 日志 |
| Antigravity | 本机已登录应用的模型额度 |
| Gemini App | 在 QuotaClock 内登录 Google 后读取额度 |
| DeepSeek、Kimi、GLM 等 | API 余额或套餐额度 |
| 119 个可选接入 | 由内置的 [CodexBar](docs/integrations/CODEXBAR_ENGINE.md) 引擎提供。每个都需要对应的登录或密钥，并非都用真实账户测试过 |

### 安装

1. 从 [Releases](https://github.com/carey-bk/QuotaClock/releases/latest) 下载 DMG，把 QuotaClock 拖入「应用程序」。
2. 打开应用，按引导连接你的服务。
3. 可选：用 macOS 的「编辑小组件」添加小组件；在「设置 → 小组件与屏保」里安装屏保。

需要 macOS 14 或更新版本，支持 Apple Silicon 和 Intel。应用使用 Developer ID 签名并通过 Apple 公证。每天自动检查一次更新，你确认后才下载。

### 使用须知

- **数据留在这台 Mac 上。** 历史记录只存在本机，保存的登录放在 macOS 钥匙串里。QuotaClock 会向你连接的服务查询数据。
- **金额是估算，** 按 API 价格和本机日志计算，不是账单。
- **Claude 的 Token 只统计 Code，** 不包含 Claude Desktop 里的普通对话。
- **切换 Codex 账户会重启 Codex，** 并中断正在运行的任务，请先完成手头的工作。

更多内容见[完整说明](docs/README.zh-Hans.md)和[英文技术文档](docs/README.md)。

<br>

## Build / 构建

<details>
<summary>Build from source / 从源码构建</summary>

Needs Xcode and XcodeGen. / 需要 Xcode 和 XcodeGen。

```sh
bash Scripts/prepare-sparkle.sh
zsh Scripts/build-provider-engine.sh
xcodegen generate
swift test
xcodebuild -project QuotaClock.xcodeproj -scheme QuotaClock \
  -configuration Debug -derivedDataPath build.noindex build
```

To distribute your own build you need your own Apple Developer team, certificates and App Group. / 如需分发自己构建的版本，要使用你自己的 Apple 开发者团队、证书和 App Group。

</details>

## License / 许可

[MIT](LICENSE). Third-party notices are in `Assets` and `Vendor/CodexBar/LICENSE`. / 第三方许可见 `Assets` 和 `Vendor/CodexBar/LICENSE`。

QuotaClock is not an official product of OpenAI, Anthropic, Google or any other provider. Accounts and figures in the pictures are made up. / QuotaClock 不是 OpenAI、Anthropic、Google 或其他服务商的官方产品。图中的账户和数据均为虚构。
