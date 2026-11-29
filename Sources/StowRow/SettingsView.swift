import AppKit
import StowRowCore
import SwiftUI

struct SettingsApplication: Identifiable {
    let id: String
    let name: String
    let icon: NSImage?
    let group: StowRowCore.Group
    let isDisabledInSystemSettings: Bool
}

struct SettingsView: View {
    let language: Language
    let preference: LanguagePreference
    let apps: [SettingsApplication]
    let hasAccess: Bool
    let isCollapsed: Bool
    let isPaused: Bool
    let canCollapse: Bool
    let message: String?
    let move: (String, StowRowCore.Group) -> Bool
    let setLanguage: (LanguagePreference) -> Void
    let requestAccess: () -> Void
    let toggleVisibility: () -> Void
    let togglePause: () -> Void
    let quit: () -> Void

    private func t(_ english: String, _ chinese: String) -> String {
        language.string(english, chinese)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 5) {
                Text(t("Menu Bar Layout", "菜单栏布局"))
                    .font(.title2.weight(.semibold))
                Text(t(
                    "Drag icons between groups. Hover over an icon to see its app name.",
                    "直接拖动图标切换分组，悬停可查看应用名称。"
                ))
                .foregroundStyle(.secondary)
            }

            if !hasAccess {
                HStack(alignment: .center, spacing: 12) {
                    Label(t("Allow access to switch menu bar visibility.", "授权后可切换菜单栏图标的显示状态。"),
                          systemImage: "folder.badge.gearshape")
                    Spacer()
                    Button(t("Allow Menu Bar Access…", "授权控制菜单栏…"), action: requestAccess)
                }
                .padding(10)
                .background(.quaternary, in: .rect(cornerRadius: 8))
            }

            HStack(alignment: .top, spacing: 14) {
                column(.visible)
                column(.tucked)
            }

            if let message {
                Text(message)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()

            HStack(spacing: 12) {
                Picker(t("Language", "语言"), selection: Binding(get: { preference }, set: setLanguage)) {
                    Text(t("Follow macOS", "跟随 macOS")).tag(LanguagePreference.system)
                    Text("简体中文").tag(LanguagePreference.simplifiedChinese)
                    Text("English").tag(LanguagePreference.english)
                }
                .fixedSize()

                Spacer()

                Menu {
                    Button(isPaused ? t("Resume Managing Icons", "恢复管理图标") : t("Pause Managing Icons", "暂停管理图标"),
                           action: togglePause)
                    Button(t("Quit StowRow", "退出 StowRow"), action: quit)
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .accessibilityLabel(t("More Actions", "更多操作"))
                }
                .menuIndicator(.hidden)
                .fixedSize()

                Button(isCollapsed ? t("Show Hidden Icons", "显示已收起图标") : t("Hide Selected Icons", "收起所选图标"),
                       action: toggleVisibility)
                .disabled(!hasAccess || (!isCollapsed && (!canCollapse || isPaused)))
            }
        }
        .padding(20)
        .frame(minWidth: 520, minHeight: 360)
    }

    private func column(_ group: StowRowCore.Group) -> some View {
        SettingsColumn(
            title: group.title(language),
            emptyTitle: t("Drop apps here", "将应用拖到这里"),
            apps: apps.filter { $0.group == group },
            group: group,
            otherGroup: group == .visible ? .tucked : .visible,
            moveLabel: group == .visible ? t("Move to Hidden", "移到隐藏") : t("Move to Always Visible", "移到常显"),
            disabledLabel: t("Off in macOS", "系统已关闭"),
            move: { id, group in
                guard apps.contains(where: { $0.id == id }) else { return false }
                return move(id, group)
            }
        )
    }
}

private struct SettingsColumn: View {
    let title: String
    let emptyTitle: String
    let apps: [SettingsApplication]
    let group: StowRowCore.Group
    let otherGroup: StowRowCore.Group
    let moveLabel: String
    let disabledLabel: String
    let move: (String, StowRowCore.Group) -> Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(title)
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text(apps.count.formatted())
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)

            Divider()

            SettingsApplicationGrid(title: title, apps: apps, group: group, otherGroup: otherGroup,
                                    moveLabel: moveLabel, disabledLabel: disabledLabel, move: move)
                .overlay {
                    if apps.isEmpty {
                        Text(emptyTitle)
                            .foregroundStyle(.secondary)
                            .allowsHitTesting(false)
                    }
                }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(.rect(cornerRadius: 10))
        .overlay {
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Color(nsColor: .separatorColor))
                .allowsHitTesting(false)
        }
    }
}
