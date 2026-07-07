import Foundation

public enum NMEAFormatter {
    public static func formatGGA(fix: GPSFix) -> String {
        let time = formatTime(fix.timestamp)
        let (lat, latDir) = formatLatitude(fix.latitude)
        let (lon, lonDir) = formatLongitude(fix.longitude)
        let numSats = String(format: "%02d", fix.satellites.count)
        let hdop = String(format: "%.1f", fix.hdop)
        let alt = String(format: "%.1f", fix.altitude)
        let body = "GPGGA,\(time),\(lat),\(latDir),\(lon),\(lonDir),1,\(numSats),\(hdop),\(alt),M,0.0,M,,"
        return wrapSentence(body)
    }

    public static func formatRMC(fix: GPSFix) -> String {
        let time = formatTime(fix.timestamp)
        let date = formatDate(fix.timestamp)
        let (lat, latDir) = formatLatitude(fix.latitude)
        let (lon, lonDir) = formatLongitude(fix.longitude)
        let speed = String(format: "%.1f", fix.speed * 1.94384)
        let course = String(format: "%.1f", fix.course)
        let body = "GPRMC,\(time),A,\(lat),\(latDir),\(lon),\(lonDir),\(speed),\(course),\(date),,,"
        return wrapSentence(body)
    }

    public static func formatGSV(fix: GPSFix) -> [String] {
        let sats = fix.satellites
        let totalMsgs = max(1, (sats.count + 3) / 4)
        var results: [String] = []
        for msgNum in 1...totalMsgs {
            let startIdx = (msgNum - 1) * 4
            let endIdx = min(startIdx + 4, sats.count)
            var body = "GPGSV,\(totalMsgs),\(msgNum),\(String(format: "%02d", sats.count))"
            for i in startIdx..<endIdx {
                let s = sats[i]
                body += ",\(String(format: "%02d", s.prn)),\(String(format: "%02d", Int(s.elevation))),\(String(format: "%03d", Int(s.azimuth))),\(String(format: "%02d", s.snr))"
            }
            results.append(wrapSentence(body))
        }
        return results
    }

    public static func formatGSA(fix: GPSFix) -> String {
        let prns = fix.satellites.prefix(12).map { String(format: "%02d", $0.prn) }
        let prnFields = (prns + Array(repeating: "", count: max(0, 12 - prns.count))).joined(separator: ",")
        let pdop = String(format: "%.1f", sqrt(fix.hdop * fix.hdop + fix.vdop * fix.vdop))
        let hdop = String(format: "%.1f", fix.hdop)
        let vdop = String(format: "%.1f", fix.vdop)
        let body = "GPGSA,A,3,\(prnFields),\(pdop),\(hdop),\(vdop)"
        return wrapSentence(body)
    }

    public static func verifyChecksum(_ sentence: String) -> Bool {
        guard let starIdx = sentence.firstIndex(of: "*"),
              let dollarIdx = sentence.firstIndex(of: "$") else { return false }
        let body = sentence[sentence.index(after: dollarIdx)..<starIdx]
        let computed = body.utf8.reduce(UInt8(0)) { $0 ^ $1 }
        let endIdx = sentence.index(starIdx, offsetBy: 3, limitedBy: sentence.endIndex) ?? sentence.endIndex
        let stated = String(sentence[sentence.index(after: starIdx)..<endIdx])
        return String(format: "%02X", computed) == stated.uppercased()
    }

    private static func wrapSentence(_ body: String) -> String {
        let checksum = body.utf8.reduce(UInt8(0)) { $0 ^ $1 }
        return "$\(body)*\(String(format: "%02X", checksum))\r\n"
    }

    private static func formatTime(_ date: Date) -> String {
        let cal = Calendar(identifier: .gregorian)
        let comps = cal.dateComponents(in: TimeZone(identifier: "UTC")!, from: date)
        return String(format: "%02d%02d%02d.00", comps.hour!, comps.minute!, comps.second!)
    }

    private static func formatDate(_ date: Date) -> String {
        let cal = Calendar(identifier: .gregorian)
        let comps = cal.dateComponents(in: TimeZone(identifier: "UTC")!, from: date)
        return String(format: "%02d%02d%02d", comps.day!, comps.month!, comps.year! % 100)
    }

    private static func formatLatitude(_ lat: Double) -> (String, String) {
        let abs = Swift.abs(lat)
        let deg = Int(abs)
        let min = (abs - Double(deg)) * 60.0
        return (String(format: "%02d%07.4f", deg, min), lat >= 0 ? "N" : "S")
    }

    private static func formatLongitude(_ lon: Double) -> (String, String) {
        let abs = Swift.abs(lon)
        let deg = Int(abs)
        let min = (abs - Double(deg)) * 60.0
        return (String(format: "%03d%07.4f", deg, min), lon >= 0 ? "E" : "W")
    }
}
