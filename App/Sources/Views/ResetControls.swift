import SwiftUI
import HeadroomCore
struct IslandCodexResetControls: View {
    @Environment(\.quotaTheme) private var theme
    @ObservedObject var controller: CodexResetController
    let data: IslandResetPageData
    let copy: AppCopy
    let isCurrent: Bool

    private var confirmation: (availableCount: Int, isRetry: Bool)? {
        switch controller.phase {
        case .confirming(let preparation): return (preparation.availableCount, preparation.isRetry)
        default: return nil
        }
    }

    var body: some View {
        VStack(spacing: 10) {
            if let preparation = confirmation {
                VStack(alignment: .leading, spacing: 12) {
                    Text(copy.text("确认额度重置", "Confirm quota reset"))
                        .font(AstaSans.semiBold(13)).foregroundStyle(theme.primaryText)
                    Text(preparation.isRetry
                        ? copy.text("上次提交结果未确认。将核对并重试同一次操作，不会改用另一张重置卡。", "The previous result is unknown. Retry the same operation without selecting another reset credit.")
                        : copy.text("将使用 1 次重置机会，重置符合条件的 Codex 用量周期。当前可用 \(preparation.availableCount) 次，操作无法撤销。", "Use one reset credit for eligible Codex usage windows. \(preparation.availableCount) available. This cannot be undone."))
                        .font(AstaSans.regular(11)).foregroundStyle(theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 8) {
                        Button { controller.cancelConfirmation() } label: {
                            Text(copy.text("取消", "Cancel")).frame(maxWidth: .infinity).frame(height: 36)
                        }
                            .buttonStyle(ResetActionStyle(primary: false))
                        Button {
                            Task { await controller.confirm() }
                        } label: {
                            Text(preparation.isRetry ? copy.text("确认重试", "Confirm retry") : copy.text("确认使用 1 次", "Use one reset"))
                                .frame(maxWidth: .infinity).frame(height: 36)
                        }.buttonStyle(ResetActionStyle(primary: false, destructive: true, emphasized: true))
                            .disabled(controller.usageDisabled)
                    }.font(AstaSans.semiBold(12)).controlSize(.large)
                }.padding(14).frame(maxWidth: .infinity, alignment: .leading)
                    .islandCardSurface(RoundedRectangle(cornerRadius: 14, style: .continuous),
                        fill: theme.noticeGlassTint, solid: theme.noticeSolidTint, glassBacking: true)
            } else {
                Button { Task { await controller.prepare() } } label: {
                    Text(actionTitle).font(AstaSans.semiBold(13))
                        .frame(maxWidth: .infinity).frame(height: 42)
                }.buttonStyle(ResetActionStyle(primary: false, destructive: true, emphasized: true, followsGlassAppearance: true))
                    .disabled(controller.usageDisabled || controller.busy || (!controller.hasPendingAttempt && (!data.canRequestReset || !isCurrent)))
                    .accessibilityHint(copy.text("先检查重置卡，再由你确认使用。", "Checks reset credits before asking you to confirm."))
            }
            Text(caption).font(AstaSans.regular(10.5)).lineSpacing(2)
                .modifier(IslandGlassForeground()).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var actionTitle: String {
        if controller.usageDisabled && !controller.busy { return copy.text("重置卡使用已禁用", "Reset credit use disabled") }
        switch controller.phase {
        case .preparing: return copy.text("正在检查重置卡…", "Checking reset credits…")
        case .submitting: return copy.text("正在重置…", "Resetting…")
        default:
            if controller.hasPendingAttempt { return copy.text("核对上次重置", "Check previous reset") }
            return data.actionTitle(copy: copy)
        }
    }

    private var caption: String {
        if controller.usageDisabled && !controller.busy {
            return copy.text("已在设置 → 用量显示中禁用重置卡使用。", "Reset credit use is disabled in Settings → Usage display.")
        }
        switch controller.phase {
        case .finished(.reset), .finished(.alreadyRedeemed):
            return copy.text("重置已确认，额度以刷新结果为准。", "Reset confirmed. Quota follows the refreshed account data.")
        case .finished(.nothingToReset): return copy.text("当前没有符合条件的用量周期，未使用重置卡。", "No eligible usage window; no reset credit used.")
        case .finished(.noCredit): return copy.text("当前没有可用重置卡。", "No reset credits available.")
        case .failed(let error):
            switch error {
            case .disabledByPreference: return copy.text("重置卡使用已禁用，未提交操作。", "Reset credit use is disabled. No request was submitted.")
            case .signInRequired: return copy.text("请先在 Codex 登录 ChatGPT 账户。", "Sign in to a ChatGPT account in Codex first.")
            case .accountChanged: return copy.text("账户或重置卡已变化，请切回原账户后重试。", "The account or reset credit changed. Return to the original account and retry.")
            case .noCredit: return copy.text("当前没有可用重置卡。", "No reset credits available.")
            case .creditDetailsUnavailable: return copy.text("无法确认可用重置卡，请刷新或更新 Codex 后重试。", "Reset credit details are unavailable. Refresh or update Codex and retry.")
            case .confirmationExpired: return copy.text("确认已过期，请重新检查。", "Confirmation expired. Check again.")
            case .storageUnavailable: return copy.text("无法安全保存重置记录，已停止操作。", "Cannot safely save the reset record. Operation stopped.")
            case .unsupported: return copy.text("当前 Codex 不支持重置接口，请更新 Codex。", "Update Codex to use the reset interface.")
            case .outcomeUnknown: return copy.text("结果尚未确认，核对重试会复用同一次操作。", "Result unknown. Retry will reuse the same operation.")
            case .connectionFailed: return copy.text("连接失败，尚未提交重置，请稍后重试。", "Connection failed before submission. Try again later.")
            case .busy: return copy.text("正在处理上一次操作。", "The previous operation is still running.")
            }
        case .preparing: return copy.text("正在读取当前账户与可用重置卡。", "Reading the current account and reset credits.")
        case .submitting: return copy.text("正在等待 Codex 确认，请勿重复操作。", "Waiting for Codex confirmation. Please do not repeat the action.")
        default:
            if controller.hasPendingAttempt { return copy.text("存在待确认的重置结果，请先核对。", "A previous reset needs reconciliation.") }
            if !isCurrent { return copy.text("请先刷新额度数据。", "Refresh quota data first.") }
            return data.caption(copy: copy)
        }
    }
}
struct ResetActionStyle: ButtonStyle {
    let primary: Bool
    var destructive = false
    var emphasized = false
    var followsGlassAppearance = false
    var subtleDestructive = false
    var cornerRadius: CGFloat = 10
    func makeBody(configuration: Configuration) -> some View {
        Surface(configuration: configuration, primary: primary, destructive: destructive, emphasized: emphasized,
            followsGlassAppearance: followsGlassAppearance, subtleDestructive: subtleDestructive, cornerRadius: cornerRadius)
    }
    private struct Surface: View {
        let configuration: Configuration
        let primary: Bool
        let destructive: Bool
        let emphasized: Bool
        let followsGlassAppearance: Bool
        let subtleDestructive: Bool
        let cornerRadius: CGFloat
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @Environment(\.isEnabled) private var enabled
        @Environment(\.colorScheme) private var colorScheme
        @Environment(\.islandGlassColorScheme) private var glassColorScheme
        @State private var hovered = false
        @Environment(\.quotaTheme) private var theme
        private var lightGlass: Bool { (followsGlassAppearance ? glassColorScheme : colorScheme) == .light }
        private var foreground: Color {
            guard enabled else {
                return theme.disabledText
            }
            if primary && !destructive { return Color(white: 0.10) }
            return theme.primaryText
        }
        private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: cornerRadius, style: .continuous) }

        @ViewBuilder private var surface: some View {
            if enabled && destructive && emphasized {
                // Native glass can desaturate a nested destructive tint inside a confirmation card.
                configuration.label.foregroundStyle(.white).background(theme.destructiveFill, in: shape)
            } else {
                configuration.label.foregroundStyle(foreground)
                    .islandGlass(shape,
                        tint: enabled && destructive ? .red.opacity(0.22) : enabled && primary ? .white.opacity(0.90) : theme.utilityTint(clearSurface: true),
                        solidTint: enabled && destructive ? theme.destructiveFill : enabled && primary ? Color(white: 0.94) : theme.utilitySolidTint,
                        clearSurface: !(enabled && primary && !destructive))
            }
        }

        var body: some View {
            surface
                .overlay {
                    if lightGlass && !destructive {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(theme.badgeHairlineBorder, lineWidth: 0.5).allowsHitTesting(false)
                    }
                }
                .brightness(configuration.isPressed && enabled ? -0.08 : hovered && enabled && !subtleDestructive ? 0.04 : 0)
                .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)).onHover { hovered = $0 }
                .animation(subtleDestructive && !reduceMotion ? .easeOut(duration: 0.16) : nil, value: hovered)
                .environment(\.colorScheme, followsGlassAppearance ? glassColorScheme : colorScheme)
        }
    }
}
