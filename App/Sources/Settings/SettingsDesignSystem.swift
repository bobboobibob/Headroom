import SwiftUI

struct SettingsPageContainer<Content: View>: View {
    @Environment(\.quotaTheme) private var theme
    let title: String
    @ViewBuilder var content: Content
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(title).font(.title3.weight(.semibold)).foregroundStyle(theme.primaryText).accessibilityAddTraits(.isHeader)
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 24).padding(.top, 28).padding(.bottom, 24)
        }
    }
}

struct SettingsSectionBlock<Content: View>: View {
    let title: String?
    @ViewBuilder var content: Content
    @Environment(\.quotaTheme) private var theme

    init(_ title: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                Text(title).font(.caption.weight(.medium)).foregroundStyle(theme.secondaryText)
                    .padding(.leading, 4).accessibilityAddTraits(.isHeader)
            }
            VStack(alignment: .leading, spacing: 12) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14).padding(.vertical, 12)
                .background(theme.settingsSectionFill, in: shape)
                .overlay {
                    shape.strokeBorder(theme.settingsSectionStroke, lineWidth: 0.5).allowsHitTesting(false)
                }
        }
    }
}

struct SettingsRow<Control: View>: View {
    @Environment(\.quotaTheme) private var theme
    let title: String
    @ViewBuilder var control: Control
    var body: some View {
        HStack(spacing: 12) {
            Text(title).foregroundStyle(theme.primaryText)
            Spacer(minLength: 8)
            control.labelsHidden()
        }
        .frame(minHeight: 26)
    }
}

struct SettingsToggle: View {
    let title: String
    @Binding var isOn: Bool
    var body: some View {
        SettingsRow(title: title) {
            Toggle(title, isOn: $isOn).toggleStyle(.switch).controlSize(.small)
        }
    }
}
