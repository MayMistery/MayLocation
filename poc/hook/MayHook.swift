import CoreLocation
import Foundation
import ObjectiveC

private var fakeLatitude: Double = 35.6762
private var fakeLongitude: Double = 139.6503
private var fakeAltitude: Double = 40.0
private var isHooked = false

@_cdecl("hook_entry")
public func hookEntry() {
    guard !isHooked else { return }
    isHooked = true

    fputs("🪝 [MayHook] Injected into PID \(ProcessInfo.processInfo.processIdentifier)\n", stderr)
    swizzleLocationManager()
    startCoordinateListener()
    fputs("🪝 [MayHook] All hooks installed, socket at /tmp/maylocation.sock\n", stderr)
}

private func makeFakeLocation() -> CLLocation {
    let jitterLat = Double.random(in: -0.00003...0.00003)
    let jitterLon = Double.random(in: -0.00003...0.00003)
    return CLLocation(
        coordinate: CLLocationCoordinate2D(
            latitude: fakeLatitude + jitterLat,
            longitude: fakeLongitude + jitterLon
        ),
        altitude: fakeAltitude + Double.random(in: -2...2),
        horizontalAccuracy: Double.random(in: 5...15),
        verticalAccuracy: Double.random(in: 3...10),
        course: Double.random(in: 0...360),
        speed: 0.0,
        timestamp: Date()
    )
}

private var originalLocationIMP: IMP?
private var originalStartIMP: IMP?

private func swizzleLocationManager() {
    let cls: AnyClass = CLLocationManager.self

    // 1. Replace `location` property getter
    let locationSel = NSSelectorFromString("location")
    guard let locationMethod = class_getInstanceMethod(cls, locationSel) else {
        fputs("🪝 [MayHook] ERROR: cannot find -[CLLocationManager location]\n", stderr)
        return
    }

    let newLocationImp: @convention(block) (AnyObject) -> CLLocation? = { _ in
        return makeFakeLocation()
    }
    originalLocationIMP = method_setImplementation(locationMethod, imp_implementationWithBlock(newLocationImp))
    fputs("🪝 [MayHook] ✅ Replaced CLLocationManager.location getter\n", stderr)

    // 2. Replace startUpdatingLocation to fire delegate callbacks
    let startSel = NSSelectorFromString("startUpdatingLocation")
    guard let startMethod = class_getInstanceMethod(cls, startSel) else {
        fputs("🪝 [MayHook] ERROR: cannot find -[CLLocationManager startUpdatingLocation]\n", stderr)
        return
    }

    typealias StartImpType = @convention(c) (AnyObject, Selector) -> Void
    let origStart = unsafeBitCast(method_getImplementation(startMethod), to: StartImpType.self)

    let newStartImp: @convention(block) (AnyObject) -> Void = { obj in
        // Call original
        origStart(obj, startSel)
        // Start injecting fake locations via delegate
        let manager = obj as! CLLocationManager
        startFakeUpdates(for: manager)
    }
    originalStartIMP = method_setImplementation(startMethod, imp_implementationWithBlock(newStartImp))
    fputs("🪝 [MayHook] ✅ Replaced CLLocationManager.startUpdatingLocation\n", stderr)
}

private var fakeTimers: [ObjectIdentifier: Timer] = [:]

private func startFakeUpdates(for manager: CLLocationManager) {
    let key = ObjectIdentifier(manager)
    guard fakeTimers[key] == nil else { return }

    DispatchQueue.global(qos: .userInitiated).async {
        let timer = Timer(timeInterval: 1.0, repeats: true) { _ in
            let fakeLoc = makeFakeLocation()
            DispatchQueue.main.async {
                manager.delegate?.locationManager?(manager, didUpdateLocations: [fakeLoc])
            }
        }
        fakeTimers[key] = timer
        let rl = RunLoop.current
        rl.add(timer, forMode: .default)
        rl.run()
    }
}

private func startCoordinateListener() {
    Thread {
        let path = "/tmp/maylocation.sock"
        unlink(path)

        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { return }

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        withUnsafeMutablePointer(to: &addr.sun_path) { ptr in
            ptr.withMemoryRebound(to: CChar.self, capacity: 104) { buf in
                _ = path.withCString { strncpy(buf, $0, 103) }
            }
        }

        withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                _ = bind(fd, sockPtr, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        listen(fd, 1)

        while true {
            var clientAddr = sockaddr_un()
            var clientLen = socklen_t(MemoryLayout<sockaddr_un>.size)
            let clientFd = withUnsafeMutablePointer(to: &clientAddr) { ptr in
                ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                    accept(fd, sockPtr, &clientLen)
                }
            }
            guard clientFd >= 0 else { continue }

            var buffer = [UInt8](repeating: 0, count: 256)
            while true {
                let n = read(clientFd, &buffer, buffer.count - 1)
                guard n > 0 else { break }
                buffer[n] = 0
                if let str = String(bytes: buffer[0..<n], encoding: .utf8) {
                    let parts = str.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ",")
                    if parts.count >= 2,
                       let lat = Double(parts[0]),
                       let lon = Double(parts[1]) {
                        fakeLatitude = lat
                        fakeLongitude = lon
                        if parts.count >= 3, let alt = Double(parts[2]) {
                            fakeAltitude = alt
                        }
                        fputs("🪝 [MayHook] Coords updated → \(lat), \(lon)\n", stderr)
                    }
                }
            }
            close(clientFd)
        }
    }.start()
}
