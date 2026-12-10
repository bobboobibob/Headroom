<p align="center"><img src="App/Resources/Assets.xcassets/AppIcon.appiconset/icon_256x256.png" width="96" height="96" alt="Headroom"></p>

# Headroom

[English](README.md) · [简体中文](README.zh-CN.md)

在 Mac 菜单栏查看 AI 工具的剩余额度和重置时间。

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-555) ![Liquid Glass](https://img.shields.io/badge/Liquid_Glass-macOS_26%2B-7669ab) ![Swift 6](https://img.shields.io/badge/Swift-6-e35932) [![GPL-3.0-only](https://img.shields.io/badge/license-GPL--3.0--only-blue)](LICENSE) [![CI](https://github.com/bobboobibob/Headroom/actions/workflows/ci.yml/badge.svg)](https://github.com/bobboobibob/Headroom/actions/workflows/ci.yml)

![使用合成用量数据的 Headroom 浅色与深色面板](docs/images/showcase.png)

<details><summary>查看浅色与深色设置窗口</summary>

![查看浅色与深色设置窗口](docs/images/settings.png)

</details>

## 功能

菜单栏可显示一至三项额度。点击即可打开对应面板，悬停可查看所选窗口、重置时间和其他已启用 Agent 的摘要。支持的数据源还会展示 Token 活动、估算成本与重置积分。估算金额可能与服务商账单有所差异。

在「设置 → 通用 → 基础设置 → 外观」选择跟随系统、浅色或深色。macOS 26 及以上使用原生 Liquid Glass；开启「降低透明度」时改用实色底板，「增强对比度」会加强文字、图表与卡片边缘。

## 安装

[最新版本](https://github.com/bobboobibob/Headroom/releases/latest) 支持 macOS 14 及以上的 Apple 芯片 Mac。打开 DMG，将 Headroom 拖入「应用程序」，或解压 ZIP 后将应用移入该目录。下载后可计算文件的 SHA-256，与同一版本的 `SHA256SUMS.txt` 核对。

发布包采用 Ad-Hoc 签名，未经 Apple 公证。若首次打开时被 macOS 拦截，请先核对下载来源与校验和，然后移除已安装副本的隔离属性并启动：

```sh
xattr -cr /Applications/Headroom.app
open /Applications/Headroom.app
```

**从源码构建。** 安装 Xcode 26 或更高版本以及 XcodeGen（`brew install xcodegen`）。在仓库根目录运行 `./script/build_and_run.sh --verify` 构建并启动调试版，或运行 `./scripts/install.sh` 安装 Release 版。默认使用 Ad-Hoc 签名。本地开发签名与测试步骤见[贡献指南](CONTRIBUTING.md)。

## 自定义菜单栏

右键菜单栏图标，选择「自定义菜单栏项…」，或从面板右上角齿轮进入「通用 → 菜单栏显示」。选择「图标 + 百分比」后，可添加已启用的厂商，为每项选择额度窗口，用上下箭头调整顺序。一个厂商也可以占两项，例如同时显示 Codex 的 5 小时和每周额度。关闭某个 Agent 会移除它的展示项。

选择「自动」时，Antigravity 和 Gemini CLI 显示剩余比例最低的模型窗口，其他厂商显示主窗口。DeepSeek 显示账户余额。明确选定的窗口在加载中显示 `…`，数据缺失时显示 `--`。「仅图标」收束为一个图标，仍可悬停查看全部摘要。旧版本选中的厂商会在首次启动时自动迁入。

## 数据来源

| Agent | 额度与用量来源 |
| --- | --- |
| Codex | 本机 Codex app-server 提供的账户配额、Tokens 历史、积分及重置额度。可在网络代理页测试 Codex 的实际额度请求。 |
| Antigravity | agy CLI 的账户用量与本地日志。手动刷新时，如果系统已有辅助功能授权，可从桌面应用的模型设置补读。 |
| Claude Code | 本地转录、账户配置中的缓存额度及已有的状态栏快照。窗口过期或缺失时，可用的 Token 统计仍单独展示。 |
| DeepSeek | 手动 API Key、环境变量或 DSH 登录配置，显示账户余额。 |
| Kimi Code | 中国区或国际区 API Key，兼容中国区本地登录缓存。 |
| OpenCode Go | 手动 Key、环境变量或本地 OpenCode 登录记录。 |
| Gemini CLI | 手动 OAuth access token 或本地 Gemini CLI 的个人 OAuth 登录状态。 |
| GitHub Copilot CLI | 手动 Token、环境变量或该 CLI 的钥匙串项目。 |
| Cursor | 手动账户 Cookie 或本机 Cursor 登录状态。 |
| Devin | 手动输入凭据和 Organization ID，桌面和 CLI 共用额度。 |

首次启动启用 Codex、Antigravity、Claude Code。其他服务可在「设置 → Agent 接入」逐项开启。手动凭据保存在 Headroom 独立的 macOS 钥匙串项目中。后台刷新禁止弹出凭据授权对话框。隐私模式隐藏面板及菜单栏的用量数字。成本图为估算，实际账单以服务商为准。

## 面板操作

| 操作 | 结果 |
| --- | --- |
| 单击其他厂商的菜单栏展示项 | 在已打开的面板内切换 Agent |
| 再点当前厂商或点击面板外 | 收起面板 |
| Esc | 从重置页返回额度页，或关闭面板 |
| ⌘R | 刷新当前 Agent |
| ⌘1 至 ⌘9 | 按显示顺序切换 Agent |
| ⌘, | 打开设置 |
| ⌘Q | 退出 Headroom |

Codex 重置卡需在应用内再次确认。遇到结果未明的操作，重试会沿用同一次请求的标识。可在「设置 → 用量模块」禁用重置卡。Claude Code 的重置页提供命令复制。

## 隐私与许可

Headroom 不安装 Shell Hook。各服务的联网查询与安全报告方式见[安全说明](SECURITY.md)。

额度适配器、用量面板、图表、票券动画及相关资源源自 [Duoasa/QuotaView，基线 `7c2bce1`](https://github.com/Duoasa/QuotaView/tree/7c2bce14f0fb5c750180c02480075b96524ef437)。本项目使用 [GPL-3.0-only 许可](LICENSE)，随应用保留 [Asta Sans 字体](App/Resources/Fonts/AstaSans-OFL.txt)、[品牌图标](App/Resources/ProviderIconNotices.txt)和 [Yams](App/Resources/YamsNotices.txt) 的声明。Headroom 为独立项目，与 OpenAI、Anthropic、Google、Cursor 等服务商无官方隶属关系。

[更新记录](CHANGELOG.md) · [贡献指南](CONTRIBUTING.md)
