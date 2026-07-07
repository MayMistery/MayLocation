import Testing
@testable import MayCore
import Foundation

@Test func ggaSentenceHasValidChecksum() {
    let fix = GPSFix(latitude: 35.6762, longitude: 139.6503, altitude: 40,
                     satellites: makeSatellites(8), hdop: 1.2)
    let gga = NMEAFormatter.formatGGA(fix: fix)
    #expect(gga.hasPrefix("$GPGGA,"))
    #expect(gga.hasSuffix("\r\n"))
    #expect(NMEAFormatter.verifyChecksum(gga))
}

@Test func rmcSentenceContainsPosition() {
    let fix = GPSFix(latitude: 35.6762, longitude: 139.6503, altitude: 40)
    let rmc = NMEAFormatter.formatRMC(fix: fix)
    #expect(rmc.contains(",3540."))
    #expect(rmc.contains(",13939."))
    #expect(NMEAFormatter.verifyChecksum(rmc))
}

@Test func gsvSentenceCountMatchesSatellites() {
    let sats = makeSatellites(10)
    let fix = GPSFix(latitude: 0, longitude: 0, altitude: 0, satellites: sats)
    let sentences = NMEAFormatter.formatGSV(fix: fix)
    #expect(sentences.count == 3) // ceil(10/4) = 3 sentences
    #expect(sentences.allSatisfy { NMEAFormatter.verifyChecksum($0) })
}

@Test func gsaSentenceHasCorrectDOP() {
    let fix = GPSFix(latitude: 0, longitude: 0, altitude: 0,
                     satellites: makeSatellites(6), hdop: 1.5, vdop: 2.1)
    let gsa = NMEAFormatter.formatGSA(fix: fix)
    #expect(gsa.contains(",1.5,"))
    #expect(gsa.contains(",2.1*"))
    #expect(NMEAFormatter.verifyChecksum(gsa))
}

func makeSatellites(_ count: Int) -> [SimulatedSatellite] {
    (1...count).map { i in
        SimulatedSatellite(prn: i + 1, elevation: Double(30 + i * 5),
                          azimuth: Double(i * 45 % 360), snr: 30 + i * 2)
    }
}
