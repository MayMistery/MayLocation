@preconcurrency import CoreLocation
import Foundation
import ObjectiveC
import MayCore

enum LocationHook {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var config = LocationConfig()
    nonisolated(unsafe) private static var jitter = GPSJitterState(centerLat: 1.2847, centerLon: 103.8610, radiusMeters: 5)
    nonisolated(unsafe) private static var timers: [ObjectIdentifier: Timer] = [:]

    static func install() {
        let cls: AnyClass = CLLocationManager.self

        let locSel = NSSelectorFromString("location")
        if let method = class_getInstanceMethod(cls, locSel) {
            let block: @convention(block) (AnyObject) -> CLLocation? = { _ in makeFake() }
            method_setImplementation(method, imp_implementationWithBlock(block))
            fputs("[MayHook] location getter hooked\n", stderr)
        }

        let startSel = NSSelectorFromString("startUpdatingLocation")
        if let method = class_getInstanceMethod(cls, startSel) {
            typealias F = @convention(c) (AnyObject, Selector) -> Void
            let orig = unsafeBitCast(method_getImplementation(method), to: F.self)
            let block: @convention(block) (AnyObject) -> Void = { obj in
                orig(obj, startSel)
                startFakeUpdates(for: obj as! CLLocationManager)
            }
            method_setImplementation(method, imp_implementationWithBlock(block))
            fputs("[MayHook] startUpdatingLocation hooked\n", stderr)
        }

        let reqSel = NSSelectorFromString("requestLocation")
        if let method = class_getInstanceMethod(cls, reqSel) {
            let block: @convention(block) (AnyObject) -> Void = { obj in
                let mgr = obj as! CLLocationManager
                let sendableMgr = UncheckedSendableBox(mgr)
                DispatchQueue.main.async {
                    let m = sendableMgr.value
                    m.delegate?.locationManager?(m, didUpdateLocations: [makeFake()])
                }
            }
            method_setImplementation(method, imp_implementationWithBlock(block))
            fputs("[MayHook] requestLocation hooked\n", stderr)
        }
    }

    static func updateConfig(_ newConfig: LocationConfig) {
        lock.lock()
        config = newConfig
        jitter = GPSJitterState(centerLat: newConfig.latitude, centerLon: newConfig.longitude, radiusMeters: newConfig.jitterRadius)
        lock.unlock()
    }

    private static func makeFake() -> CLLocation {
        lock.lock()
        var j = jitter
        let pos = j.nextPosition()
        jitter = j
        let cfg = config
        lock.unlock()
        return CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: pos.lat, longitude: pos.lon),
            altitude: cfg.altitude + Double.random(in: -2...2),
            horizontalAccuracy: Double.random(in: cfg.accuracyMin...cfg.accuracyMax),
            verticalAccuracy: Double.random(in: 3...10),
            course: Double.random(in: 0...360),
            speed: 0,
            timestamp: Date()
        )
    }

    private static func startFakeUpdates(for manager: CLLocationManager) {
        let key = ObjectIdentifier(manager)
        lock.lock()
        let exists = timers[key] != nil
        lock.unlock()
        guard !exists else { return }

        let sendableMgr = UncheckedSendableBox(manager)
        let thread = Thread {
            let timer = Timer(timeInterval: 1.0 / config.updateHz, repeats: true) { [weak manager] _ in
                guard manager != nil else {
                    Thread.current.cancel()
                    return
                }
                let loc = makeFake()
                let m = sendableMgr.value
                DispatchQueue.main.async {
                    m.delegate?.locationManager?(m, didUpdateLocations: [loc])
                }
            }
            lock.lock()
            timers[key] = timer
            lock.unlock()
            RunLoop.current.add(timer, forMode: .default)
            RunLoop.current.run()
        }
        thread.qualityOfService = .userInitiated
        thread.start()
    }
}

private struct UncheckedSendableBox<T>: @unchecked Sendable {
    let value: T
    init(_ value: T) { self.value = value }
}
