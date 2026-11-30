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
    let launchesAtLogin: Bool
    let apps: [SettingsApplication]
    let hasAccess: Bool
    let message: String?
    let move: (String, StowRowCore.Group) -> Bool
    let requestLaunchAtLogin: (Bool) -> Void
    let requestAccess: () -> Void
    let quit: () -> Void

    private func t(_ english: String, _ chinese: String) -> String {
        language.string(english, chinese)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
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
                VStack(alignment: .leading, spacing: 8) {
                    Label(t("Allow access to switch menu bar visibility.", "授权后可切换菜单栏图标的显示状态。"),
                          systemImage: "folder.badge.gearshape")
                    Button(t("Allow Menu Bar Access…", "授权控制菜单栏…"), action: requestAccess)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.quaternary, in: .rect(cornerRadius: 8))
            }

            stackedGroups

            if let message {
                Text(message)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()

            HStack(spacing: 12) {
                Toggle(t("Launch at Login", "登录时启动"),
                       isOn: Binding(get: { launchesAtLogin }, set: requestLaunchAtLogin))
                    .toggleStyle(.checkbox)

                Spacer()

                Button(t("Quit", "退出"), action: quit)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var stackedGroups: some View {
        let visible = apps.filter { $0.group == .visible }
        let hidden = apps.filter { $0.group == .tucked }
        let spacing: CGFloat = 10

        return GeometryReader { proxy in
            let availableHeight = max(0, proxy.size.height - spacing)
            let width = proxy.size.width
            let minimum = min(availableHeight / 2, SettingsGroup.preferredHeight(appCount: 1, width: width))
            let visibleHeight = SettingsGroup.preferredHeight(appCount: visible.count, width: width)
            let hiddenHeight = SettingsGroup.preferredHeight(appCount: hidden.count, width: width)
            let preferredTop = availableHeight * visibleHeight / (visibleHeight + hiddenHeight)
            let topHeight = min(max(minimum, preferredTop), availableHeight - minimum)

            VStack(spacing: spacing) {
                group(.visible, apps: visible).frame(height: topHeight)
                group(.tucked, apps: hidden).frame(height: availableHeight - topHeight)
            }
        }
    }

    private func group(_ group: StowRowCore.Group, apps: [SettingsApplication]) -> some View {
        SettingsGroup(
            title: group.title(language),
            emptyTitle: t("Drop apps here", "将应用拖到这里"),
            apps: apps,
            group: group,
            otherGroup: group == .visible ? .tucked : .visible,
            moveLabel: group == .visible ? t("Move to Hidden", "移到隐藏") : t("Move to Always Visible", "移到常显"),
            disabledLabel: t("Off in macOS", "系统已关闭"),
            move: { id, group in
                guard self.apps.contains(where: { $0.id == id }) else { return false }
                return move(id, group)
            }
        )
    }
}

private struct SettingsGroup: View {
    private static let headerHeight: CGFloat = 36

    static func preferredHeight(appCount: Int, width: CGFloat) -> CGFloat {
        headerHeight + 1 + SettingsApplicationGrid.preferredHeight(appCount: appCount, width: width)
    }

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
            .frame(height: Self.headerHeight)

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
