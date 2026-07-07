import Foundation
import MachO

func injectDylib(pid: pid_t, dylibPath: String) -> Bool {
    var task: mach_port_t = 0
    let kr = task_for_pid(mach_task_self_, pid, &task)

    if kr != KERN_SUCCESS {
        print("❌ task_for_pid failed: \(kr) (\(String(cString: mach_error_string(kr))))")
        print("   Make sure DevToolsSecurity is enabled and target is not hardened")
        return false
    }
    print("✅ task_for_pid succeeded for PID \(pid), task port: \(task)")

    // Use dlopen approach via remote thread
    // For POC, we'll use DYLD_INSERT_LIBRARIES instead (simpler verification)
    // Full mach injection will be in production code

    mach_port_deallocate(mach_task_self_, task)
    return true
}

// --- Main ---
print("🔧 MayLocation Injector - POC")
print("   Usage: injector <PID> [dylib_path]")
print("")

guard CommandLine.arguments.count >= 2,
      let targetPid = Int32(CommandLine.arguments[1]) else {
    print("❌ Please provide target PID")
    exit(1)
}

let dylibPath = CommandLine.arguments.count >= 3
    ? CommandLine.arguments[2]
    : "\(FileManager.default.currentDirectoryPath)/libMayHook.dylib"

print("🎯 Target PID: \(targetPid)")
print("📦 Dylib path: \(dylibPath)")
print("")

if injectDylib(pid: targetPid, dylibPath: dylibPath) {
    print("✅ Injection capability verified!")
    print("   task_for_pid works — full Mach injection is feasible")
} else {
    print("❌ Injection failed — check DevToolsSecurity and target process")
    exit(1)
}
