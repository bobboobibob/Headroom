import SwiftUI
import HeadroomCore

struct SettingsAgentsPage: View {
    @ObservedObject var dashboard: QuotaDashboardModel
    @ObservedObject var prefs: AppPreferences
    @State private var editing: QuotaProviderID?
    @State private var agyPath: String?
    private var copy: AppCopy { prefs.copy }

    var body: some View {
        Group {
            group(copy.text("本地 Agent", "Local agents"), agents: Array(AppPreferences.providers.prefix(3)))
            group(copy.text("其他 Agent", "Other agents"), agents: Array(AppPreferences.providers.dropFirst(3)))
        }
        .onAppear { agyPath = AntigravityCLI.executable()?.path }
        .sheet(item: $editing) { provider in
            CredentialEditor(provider: provider, copy: copy, store: dashboard.agentQuotaStore,
                             onSaved: { dashboard.credentialsChanged(for: provider) })
        }
    }
    private func group(_ title: String, agents: [QuotaProviderID]) -> some View {
        SettingsSectionBlock(title) {
            ForEach(agents) { id in
                HStack(spacing: 10) {
                    IslandUsageBrandIcon(provider: id, size: 22)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(id.quotaName)
                        Text(status(id)).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    }
                    Spacer()
                    if id.quotaSource != nil {
                        Button { editing = id } label: { Image(systemName: "key") }
                            .accessibilityLabel(copy.text("配置凭据", "Configure credentials") + " " + id.quotaName)
                    }
                    Button {
                        if id == .antigravity { agyPath = AntigravityCLI.executable()?.path }
                        dashboard.refresh(id)
                    } label: { Image(systemName: "arrow.clockwise") }
                        .disabled(!prefs.enabled.contains(id) && id != .antigravity)
                        .accessibilityLabel(copy.text("重新检测", "Check again") + " " + id.quotaName)
                    Toggle(id.quotaName, isOn: Binding(get: { prefs.enabled.contains(id) }, set: {
                        prefs.setProviderEnabled(id, $0)
                    })).toggleStyle(.switch).labelsHidden()
                }.frame(minHeight: 32)
            }
        }
    }
    private func status(_ id: QuotaProviderID) -> String {
        if !prefs.enabled.contains(id) { return copy.text("已关闭", "Off") }
        if dashboard.loading.contains(id) { return copy.text("检查中…", "Checking…") }
        switch id {
        case .codex:
            if let snapshot = dashboard.codexStore.snapshot { return prefs.privacyMode ? copy.text("已就绪", "Ready") : snapshot.planType }
            if CodexExecutableLocator.locate() == nil { return copy.text("未检测到 Codex CLI", "Codex CLI not found") }
        case .antigravity:
            if let agyPath { return (dashboard.antigravity?.account == nil ? copy.text("额度暂不可用", "Quota unavailable") : copy.text("已就绪", "Ready")) + " · " + agyPath }
            return copy.text("未检测到 agy CLI", "agy CLI not found")
        case .claudeCode:
            if prefs.privacyMode { return copy.text("隐私模式下已暂停", "Paused in privacy mode") }
            if dashboard.claude?.quotaState == .available { return copy.text("已就绪", "Ready") }
            if FileManager.default.fileExists(atPath: FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/projects").path) {
                return copy.text("已检测到本地转录，等待额度数据", "Local transcripts available, waiting for quota")
            }
        default:
            if dashboard.external[id]?.report != nil { return copy.text("已就绪", "Ready") }
            if dashboard.needsLogin.contains(id) { return copy.text("需要登录或配置凭据", "Sign in or configure credentials") }
        }
        return copy.text("额度暂不可用", "Quota unavailable")
    }
}

private struct CredentialEditor: View {
    let provider: QuotaProviderID
    let copy: AppCopy
    let store: AgentQuotaStore
    let onSaved: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var credential = ""
    @State private var organization = ""
    @State private var region = "china"
    @State private var busy = false
    @State private var failure = false
    @State private var hasSavedCredential: Bool?
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(provider.quotaName).font(.title2.bold())
            if let hasSavedCredential {
                Text(hasSavedCredential ? copy.text("钥匙串中已保存凭据", "Credentials saved in Keychain") : copy.text("当前使用自动发现", "Using automatic discovery"))
                    .font(.caption).foregroundStyle(.secondary)
            }
            SecureField(provider == .cursor ? "Cookie" : "API Key / Token", text: $credential)
            if provider.isDevin { TextField("Organization ID", text: $organization) }
            if provider == .kimiCode {
                Picker(copy.text("区域", "Region"), selection: $region) {
                    Text(copy.text("中国区", "China")).tag("china")
                    Text(copy.text("国际区", "International")).tag("international")
                }
            }
            if failure { Text(copy.text("钥匙串操作失败，请解锁钥匙串后重试。", "Keychain unavailable. Unlock it and try again.")).foregroundStyle(.red) }
            HStack {
                Button(copy.text("清除已保存凭据", "Clear saved credentials"), role: .destructive) { save(clear: true) }
                Spacer()
                Button(copy.text("取消", "Cancel")) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(copy.text("保存", "Save")) { save(clear: false) }.keyboardShortcut(.defaultAction)
                    .disabled(credential.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (provider.isDevin && organization.isEmpty))
            }
        }.padding(20).frame(width: 420).disabled(busy).interactiveDismissDisabled(busy)
        .task {
            guard let source = provider.quotaSource else { return }
            do { hasSavedCredential = try await !store.keychain.read(account: source).isEmpty }
            catch { failure = true }
        }
    }
    private func save(clear: Bool) {
        guard !busy else { return }
        busy = true
        var fields = ["credential": credential.trimmingCharacters(in: .whitespacesAndNewlines)]
        if provider.isDevin { fields["organization"] = organization }
        if provider == .kimiCode { fields["kimiRegion"] = region }
        Task {
            defer { busy = false }
            do {
                try await store.save(clear ? [:] : fields, for: provider)
                credential = ""
                onSaved()
                dismiss()
            } catch { failure = true }
        }
    }
}
