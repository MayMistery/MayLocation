import Foundation
import AppKit
import Observation

@Observable
final class ProcessManager {
    var runningApps: [AppInfo] = []
    var filter: String = ""

    struct AppInfo: Identifiable {
        let id: pid_t
        let name: String
        let bundleURL: URL?
        let icon: NSImage?
    }

    var filtered: [AppInfo] {
        if filter.isEmpty { return runningApps }
        return runningApps.filter { $0.name.localizedCaseInsensitiveContains(filter) }
    }

    func refresh() {
        runningApps = NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap { app in
                guard let name = app.localizedName else { return nil }
                return AppInfo(
                    id: app.processIdentifier,
                    name: name,
                    bundleURL: app.bundleURL,
                    icon: app.icon
                )
            }
            .sorted { $0.name < $1.name }
    }
}
