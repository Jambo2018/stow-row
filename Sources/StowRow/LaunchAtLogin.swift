import ServiceManagement

struct LaunchAtLogin {
    let status: () -> SMAppService.Status
    let setEnabled: (Bool) throws -> Void

    static let system = LaunchAtLogin(
        status: { SMAppService.mainApp.status },
        setEnabled: { enabled in
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        }
    )

    static func isSelected(_ status: SMAppService.Status) -> Bool {
        status == .enabled || status == .requiresApproval
    }
}
