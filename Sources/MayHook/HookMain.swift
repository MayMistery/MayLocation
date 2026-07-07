import Foundation
import MayCore

nonisolated(unsafe) private var isInitialized = false

@_cdecl("hook_entry")
public func hookEntry() {
    guard !isInitialized else { return }
    isInitialized = true
    fputs("[MayHook] Injected into PID \(ProcessInfo.processInfo.processIdentifier)\n", stderr)
    LocationHook.install()
    SocketClient.shared.connect()
    fputs("[MayHook] All hooks active\n", stderr)
}
