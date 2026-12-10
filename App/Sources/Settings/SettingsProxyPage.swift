import SwiftUI
import HeadroomCore

struct SettingsProxyPage: View {
    enum Mode: String, CaseIterable { case direct, system, http, socks5 }
    @ObservedObject var prefs: AppPreferences
    @ObservedObject var store: CodexStatusStore
    @State private var mode = Mode.system
    @State private var host = ""
    @State private var port = ""
    @State private var failure: ProxyConnectionFailure?
    private var configuration: ProxyConfiguration {
        var value = ProxyConfiguration(isEnabled: mode == .http || mode == .socks5, scheme: mode == .socks5 ? .socks5 : .http,
                                       host: host, port: port)
        value.useSystemProxy = mode == .system
        return value
    }
    var body: some View {
        let copy = prefs.copy
        SettingsSectionBlock {
            SettingsRow(title: copy.text("Codex 连接方式", "Codex connection")) {
                Picker(copy.text("Codex 连接方式", "Codex connection"), selection: $mode) {
                    Text(copy.text("直连", "Direct")).tag(Mode.direct)
                    Text(copy.text("系统代理", "System proxy")).tag(Mode.system)
                    Text("HTTP").tag(Mode.http)
                    Text("SOCKS5").tag(Mode.socks5)
                }.fixedSize()
            }
            if configuration.isEnabled {
                SettingsRow(title: copy.text("服务器地址", "Server address")) {
                    TextField(copy.text("服务器地址", "Server address"), text: $host).frame(maxWidth: 180)
                }
                SettingsRow(title: copy.text("端口", "Port")) {
                    TextField(copy.text("端口", "Port"), text: $port).frame(maxWidth: 90)
                }
            }
            HStack {
                Button(copy.text("测试连接", "Test connection")) { act(save: false) }
                Button(copy.text("保存", "Save")) { act(save: true) }
                    .disabled(configuration == prefs.proxyConfiguration)
            }
            if let failure { Text(copy.proxyFailure(failure)).foregroundStyle(.red) }
            else if store.proxyTestState != .idle { Text(copy.proxyTestStatus(store.proxyTestState)) }
        }
        .onAppear {
            let config = prefs.proxyConfiguration
            mode = config.useSystemProxy == true ? .system : config.isEnabled ? (config.scheme == .http ? .http : .socks5) : .direct
            host = config.host; port = config.port
        }
        .onDisappear { store.cancelProxyTest() }
        .onChange(of: configuration) { _, _ in failure = nil; store.cancelProxyTest() }
    }
    private func act(save: Bool) {
        do {
            var config = configuration
            if config.isEnabled { config = try config.validated() }
            else { config.host = "127.0.0.1"; config.port = "7890" }
            failure = nil
            if save { prefs.proxyConfiguration = config }
            else { store.testProxyConnection(config) }
        } catch { failure = .classify(error) }
    }
}

extension AppCopy {
    func proxyFailure(_ failure: ProxyConnectionFailure) -> String {
        switch failure {
        case .invalidHost:
            text("请输入有效 IP 或主机名，不要包含协议、路径或账号密码。", "Enter a valid IP or hostname without a protocol, path, or credentials.")
        case .invalidPort:
            text("端口必须是 1–65535 的整数。", "Port must be an integer from 1 to 65535.")
        case .authenticationUnsupported:
            text("首版不支持需要账号密码的代理。", "Proxies requiring a username or password are not supported.")
        case .codexNotFound:
            text("找不到 Codex，请先安装 Codex。", "Codex was not found. Install Codex first.")
        case .timedOut:
            text("查询超时，请检查代理地址、端口和网络。", "The request timed out. Check the proxy address, port, and network.")
        case .permissionDenied:
            text("无法访问账户额度，请检查 Codex 登录状态和账户权限。", "Quota access was denied. Check your Codex sign-in and account permissions.")
        case .invalidResponse:
            text("连接未返回有效额度数据。", "The connection did not return valid quota data.")
        case .connectionFailed:
            text("额度查询失败，请检查代理是否可用，以及 Codex 是否已登录。", "Quota request failed. Check that the proxy is available and Codex is signed in.")
        }
    }

    func proxyTestStatus(_ state: ProxyConnectionTestState) -> String {
        switch state {
        case .idle: text("连接测试会通过代理查询账户额度。", "The connection test queries account quota through the proxy.")
        case .testing: text("正在通过代理查询额度…", "Querying quota through the proxy…")
        case .success: text("连接成功，已获取有效额度数据。", "Connected. Valid quota data was received.")
        case .failed(let failure): proxyFailure(failure)
        }
    }
}
