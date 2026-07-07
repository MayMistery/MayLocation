@preconcurrency import CoreLocation
import Foundation
import ObjectiveC
import MayCore

enum LocationHook {
    nonisolated(unsafe) private static var config = LocationConfig()
    nonisolated(unsafe) private static var jitter = GPSJitterState(centerLat: 35.6762, centerLon: 139.6503, radiusMeters: 5)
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
        config = newConfig
        jitter = GPSJitterState(centerLat: newConfig.latitude, centerLon: newConfig.longitude, radiusMeters: newConfig.jitterRadius)
    }

    private static func makeFake() -> CLLocation {
        var j = jitter
        let pos = j.nextPosition()
        jitter = j
        return CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: pos.lat, longitude: pos.lon),
            altitude: config.altitude + Double.random(in: -2...2),
            horizontalAccuracy: Double.random(in: config.accuracyMin...config.accuracyMax),
            verticalAccuracy: Double.random(in: 3...10),
            course: Double.random(in: 0...360),
            speed: 0,
            timestamp: Date()
        )
    }

    private static func startFakeUpdates(for manager: CLLocationManager) {
        let key = ObjectIdentifier(manager)
        guard timers[key] == nil else { return }
        let sendableMgr = UncheckedSendableBox(manager)
        DispatchQueue.global(qos: .userInitiated).async {
            let timer = Timer(timeInterval: 1.0 / config.updateHz, repeats: true) { _ in
                let loc = makeFake()
                let m = sendableMgr.value
                DispatchQueue.main.async {
                    m.delegate?.locationManager?(m, didUpdateLocations: [loc])
                }
            }
            timers[key] = timer
            RunLoop.current.add(timer, forMode: .default)
            RunLoop.current.run()
        }
    }
}

private struct UncheckedSendableBox<T>: @unchecked Sendable {
    let value: T
    init(_ value: T) { self.value = value }
}
