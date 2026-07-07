import CoreLocation
import Foundation

// Flush stdout immediately
setbuf(stdout, nil)

print("🎯 Target app started (PID: \(ProcessInfo.processInfo.processIdentifier))")
print("   Checking CLLocationManager availability...")

let manager = CLLocationManager()
print("   Auth status: \(manager.authorizationStatus.rawValue)")
print("   Location property: \(String(describing: manager.location))")
print("")
print("   ✅ CoreLocation framework loaded and functional")
print("   Waiting for hook injection... (Ctrl+C to stop)")

class Delegate: NSObject, CLLocationManagerDelegate {
    func locationManager(_ m: CLLocationManager, didUpdateLocations locs: [CLLocation]) {
        guard let l = locs.last else { return }
        print("📍 [\(Date())] \(l.coordinate.latitude), \(l.coordinate.longitude) | acc: \(l.horizontalAccuracy)m")
    }
    func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        print("🔑 Auth changed: \(m.authorizationStatus.rawValue)")
    }
}

let del = Delegate()
manager.delegate = del
manager.desiredAccuracy = kCLLocationAccuracyBest

signal(SIGINT) { _ in
    print("\n👋 Exiting")
    exit(0)
}
signal(SIGTERM) { _ in
    print("\n👋 Terminated")
    exit(0)
}

// Try to request authorization and start
manager.startUpdatingLocation()

// Poll location every 2s as fallback
DispatchQueue.global().async {
    for i in 1...5 {
        sleep(1)
        let loc = manager.location
        if let l = loc {
            print("📍 [poll \(i)] \(l.coordinate.latitude), \(l.coordinate.longitude) | acc: \(l.horizontalAccuracy)m")
        } else {
            print("📍 [poll \(i)] location = nil (no auth or no fix)")
        }
    }
    print("\n✅ Poll complete. Full test done.")
    exit(0)
}

RunLoop.main.run()
