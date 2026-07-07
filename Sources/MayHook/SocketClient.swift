import Foundation
import MayCore
@preconcurrency import MayHookC

final class SocketClient: @unchecked Sendable {
    static let shared = SocketClient()
    private var fd: Int32 = -1
    private var buffer = Data()

    func connect() {
        let pid = ProcessInfo.processInfo.processIdentifier
        let path = "/tmp/maylocation-\(pid)"

        Thread {
            var backoff: UInt32 = 1
            while true {
                self.fd = socket(AF_UNIX, SOCK_STREAM, 0)
                guard self.fd >= 0 else { sleep(backoff); continue }

                var addr = sockaddr_un()
                addr.sun_family = sa_family_t(AF_UNIX)
                withUnsafeMutablePointer(to: &addr.sun_path) { ptr in
                    ptr.withMemoryRebound(to: CChar.self, capacity: 104) { buf in
                        _ = path.withCString { strncpy(buf, $0, 103) }
                    }
                }
                let result = withUnsafePointer(to: &addr) { ptr in
                    ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                        Darwin.connect(self.fd, sockPtr, socklen_t(MemoryLayout<sockaddr_un>.size))
                    }
                }
                if result != 0 {
                    close(self.fd)
                    sleep(min(backoff, 10))
                    backoff = min(backoff * 2, 10)
                    continue
                }
                backoff = 1
                fputs("[MayHook] Connected to coordinator\n", stderr)
                self.readLoop()
                sleep(1)
            }
        }.start()
    }

    private func readLoop() {
        var buf = [UInt8](repeating: 0, count: 4096)
        while true {
            let n = read(fd, &buf, buf.count)
            guard n > 0 else { break }
            buffer.append(contentsOf: buf[0..<n])
            processBuffer()
        }
        close(fd); fd = -1
    }

    private func processBuffer() {
        while true {
            guard let (msg, consumed) = try? WireCodec.decode(from: buffer) else { break }
            buffer.removeFirst(consumed)
            handleMessage(msg)
        }
    }

    private func handleMessage(_ msg: MayMessage) {
        switch msg {
        case .updateLocation(let config):
            LocationHook.updateConfig(config)
        case .updateFingerprint(let profile):
            applyFingerprint(profile)
        case .ping:
            if let data = try? WireCodec.encode(.pong) {
                _ = write(fd, [UInt8](data), data.count)
            }
        default: break
        }
    }

    private func applyFingerprint(_ profile: FingerprintProfile) {
        profile.hardwareUUID.withCString { strncpy(&g_may_config.hardware_uuid.0, $0, Int(MAY_MAX_UUID_LEN) - 1) }
        profile.serialNumber.withCString { strncpy(&g_may_config.serial_number.0, $0, Int(MAY_MAX_SERIAL_LEN) - 1) }
        profile.model.withCString { strncpy(&g_may_config.model.0, $0, Int(MAY_MAX_MODEL_LEN) - 1) }
        profile.hostname.withCString { strncpy(&g_may_config.hostname.0, $0, Int(MAY_MAX_HOSTNAME_LEN) - 1) }
        profile.macAddress.withCString { strncpy(&g_may_config.mac_address.0, $0, Int(MAY_MAX_MAC_LEN) - 1) }
        profile.cpuBrand.withCString { strncpy(&g_may_config.cpu_brand.0, $0, Int(MAY_MAX_CPU_BRAND_LEN) - 1) }
        g_may_config.cpu_cores = Int32(profile.cpuCores)
        g_may_config.memory_bytes = Int64(profile.memoryGB) * 1024 * 1024 * 1024
        g_may_config.canvas_seed = profile.canvasSeed
        g_may_config.audio_seed = profile.audioSeed
        g_may_config.enabled_layers = Int32(profile.enabledLayers.rawValue)
        fputs("[MayHook] Fingerprint applied: \(profile.name)\n", stderr)
    }
}
