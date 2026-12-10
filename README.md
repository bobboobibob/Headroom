<p align="center"><img src="App/Resources/Assets.xcassets/AppIcon.appiconset/icon_256x256.png" width="96" height="96" alt="Headroom"></p>

# Headroom

[English](README.md) · [简体中文](README.zh-CN.md)

See how much AI quota you have left and when it resets, right in your Mac’s menu bar.

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-555) ![Liquid Glass](https://img.shields.io/badge/Liquid_Glass-macOS_26%2B-7669ab) ![Swift 6](https://img.shields.io/badge/Swift-6-e35932) [![GPL-3.0-only](https://img.shields.io/badge/license-GPL--3.0--only-blue)](LICENSE) [![CI](https://github.com/bobboobibob/Headroom/actions/workflows/ci.yml/badge.svg)](https://github.com/bobboobibob/Headroom/actions/workflows/ci.yml)

![Headroom usage panel in light and dark appearances, showing synthetic usage](docs/images/showcase.png)

<details><summary>Light and dark settings windows</summary>

![Light and dark settings windows](docs/images/settings.png)

</details>

## What you can see

- Pin up to three quota windows, including two windows from the same provider. Click an item to open its panel or hover to see a summary.
- Explore token activity, estimated cost and upcoming resets when the data source provides them. Estimates may differ from your provider’s bill.
- Match the system appearance or choose light or dark. The panel and settings use native Liquid Glass on macOS 26 and later, with support for Reduce Transparency and Increase Contrast.

## Install

The [latest release](https://github.com/bobboobibob/Headroom/releases/latest) runs on Apple silicon Macs with macOS 14 or later. Download the DMG and drag Headroom to Applications, or unzip the ZIP and move the app there. To verify a download, compare its SHA-256 digest with the entry in `SHA256SUMS.txt` from the same release.

The release is ad-hoc signed and has no Apple notarization. If macOS blocks the first launch after you have verified your download, remove quarantine from the installed copy and open it:

```sh
xattr -cr /Applications/Headroom.app
open /Applications/Headroom.app
```

**Build from source.** Install Xcode 26 or later and XcodeGen (`brew install xcodegen`). From the repository root run `./script/build_and_run.sh --verify` to build and launch a debug copy. Run `./scripts/install.sh` for a Release installation. Both default to ad-hoc signing. Optional local signing and test instructions are in [Contributing](CONTRIBUTING.md).

## Supported agents

| Agent | Usage source |
| --- | --- |
| Codex | Local Codex app-server for quota windows, token history, credits and reset availability. |
| Antigravity | agy CLI and local usage logs. Manual refresh can supplement model quotas from the desktop app when Accessibility permission is already granted. |
| Claude Code | Local transcripts, account configuration and existing status-line quota snapshots. Token statistics can remain available after a window expires. |
| DeepSeek | API key supplied in Settings, environment variable or local DSH login for account balance. |
| Kimi Code | Chinese or international API key, with support for the local Chinese login cache. |
| OpenCode Go | Explicit key, environment variable or local OpenCode login. |
| Gemini CLI | OAuth access token supplied in Settings or local personal CLI login. |
| GitHub Copilot CLI | Explicit token, environment variable or CLI Keychain entry. |
| Cursor | Account cookie supplied in Settings or existing local desktop login. |
| Devin | Explicit credential and organization ID. Desktop and CLI share quota. |

## Menu bar and shortcuts

Right-click a menu bar item and select the customization command, or open **Settings → General**. Choose icon and percentage, assign each item a quota window, and reorder items using the arrows. Icon-only mode collapses the menu bar to one item. In automatic mode, Antigravity and Gemini CLI show the lowest remaining model window. DeepSeek shows a balance. A loading value appears as `…` and a missing value as `--`.

| With the panel open | Action |
| --- | --- |
| Click another menu bar item | Switch agent |
| Click the current item or outside the panel | Close the panel |
| Esc | Return from the reset page or close the panel |
| ⌘R | Refresh the selected agent |
| ⌘1–⌘9 | Select an agent by position |
| ⌘, / ⌘Q | Open settings / quit |

## Privacy and account actions

Codex, Antigravity and Claude Code are enabled by default. Enable other integrations individually in Settings. Manual credentials stay in Headroom’s macOS Keychain items. Background refresh does not prompt for credential access. Privacy mode hides usage figures. Headroom installs no shell hooks.

The Codex reset card requires confirmation before consuming a reset credit. A retry after an uncertain result reuses the request identifier. Disable the card under Usage settings. The Claude Code reset page offers a command to copy. See the [security policy](SECURITY.md).

## License and credits

Headroom derives from [Duoasa/QuotaView at `7c2bce1`](https://github.com/Duoasa/QuotaView/tree/7c2bce14f0fb5c750180c02480075b96524ef437) and uses the [GPL-3.0-only license](LICENSE). The app includes notices for [Asta Sans](App/Resources/Fonts/AstaSans-OFL.txt), [provider artwork](App/Resources/ProviderIconNotices.txt) and [Yams](App/Resources/YamsNotices.txt). This independent project has no official affiliation with OpenAI, Anthropic, Google, Cursor or the other supported providers.

[Changelog](CHANGELOG.md) · [Contributing](CONTRIBUTING.md)
