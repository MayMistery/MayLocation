import Foundation
import AppKit

enum InjectionMethod: Sendable {
    case dyldLaunch
    case taskForPid
}

struct InjectionResult: Sendable {
    var pid: pid_t
    var method: InjectionMethod
    var success: Bool
    var error: String?
}

enum InjectionEngine {
    static var hookDylibPath: String {
        let bundle = Bundle.main.bundlePath
        let inBundle = "\(bundle)/Contents/Frameworks/libMayHook.dylib"
        if FileManager.default.fileExists(atPath: inBundle) { return inBundle }
        // Development fallback: look in .build directory
        let cwd = FileManager.default.currentDirectoryPath
        let debugPath = "\(cwd)/.build/debug/libMayHook.dylib"
        if FileManager.default.fileExists(atPath: debugPath) { return debugPath }
        // Try relative to executable
        let execDir = Bundle.main.executableURL?.deletingLastPathComponent().path ?? cwd
        return "\(execDir)/libMayHook.dylib"
    }

    @MainActor
    static func launchWithDYLD(bundlePath: String) async throws -> InjectionResult {
        let dylibPath = hookDylibPath
        guard FileManager.default.fileExists(atPath: dylibPath) else {
            return InjectionResult(pid: 0, method: .dyldLaunch, success: false,
                                   error: "Hook dylib not found at \(dylibPath)")
        }

        let url = URL(fileURLWithPath: bundlePath)
        let config = NSWorkspace.OpenConfiguration()
        config.environment = ["DYLD_INSERT_LIBRARIES": dylibPath]

        do {
            let app = try await NSWorkspace.shared.openApplication(at: url, configuration: config)
            return InjectionResult(pid: pid_t(app.processIdentifier), method: .dyldLaunch, success: true, error: nil)
        } catch {
            return InjectionResult(pid: 0, method: .dyldLaunch, success: false, error: error.localizedDescription)
        }
    }

    static func attachToRunning(pid: pid_t) -> InjectionResult {
        var task: mach_port_t = 0
        let kr = task_for_pid(mach_task_self_, pid, &task)
        guard kr == KERN_SUCCESS else {
            return InjectionResult(pid: pid, method: .taskForPid, success: false,
                                   error: "task_for_pid failed: \(kr) - enable DevToolsSecurity")
        }
        mach_port_deallocate(mach_task_self_, task)
        return InjectionResult(pid: pid, method: .taskForPid, success: true, error: nil)
    }
}
