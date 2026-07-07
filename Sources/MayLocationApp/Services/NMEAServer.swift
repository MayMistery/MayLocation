import Foundation
import Observation
import MayCore

@Observable
final class NMEAServer: @unchecked Sendable {
    var isRunning = false
    var clientCount = 0
    private var serverFd: Int32 = -1
    private var clients: [Int32] = []
    private let port: UInt16 = 4352
    private var acceptThread: Thread?

    func start() {
        serverFd = socket(AF_INET, SOCK_STREAM, 0)
        guard serverFd >= 0 else { return }

        var opt: Int32 = 1
        setsockopt(serverFd, SOL_SOCKET, SO_REUSEADDR, &opt, socklen_t(MemoryLayout<Int32>.size))

        var addr = sockaddr_in()
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = port.bigEndian
        addr.sin_addr.s_addr = INADDR_ANY

        let bindResult = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                bind(serverFd, sockPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard bindResult == 0 else { close(serverFd); return }
        listen(serverFd, 5)
        isRunning = true

        acceptThread = Thread {
            while self.isRunning {
                var clientAddr = sockaddr_in()
                var len = socklen_t(MemoryLayout<sockaddr_in>.size)
                let clientFd = withUnsafeMutablePointer(to: &clientAddr) { ptr in
                    ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                        accept(self.serverFd, sockPtr, &len)
                    }
                }
                if clientFd >= 0 {
                    self.clients.append(clientFd)
                    self.clientCount = self.clients.count
                }
            }
        }
        acceptThread?.start()
    }

    func broadcast(fix: GPSFix) {
        let gga = NMEAFormatter.formatGGA(fix: fix)
        let rmc = NMEAFormatter.formatRMC(fix: fix)
        let gsv = NMEAFormatter.formatGSV(fix: fix)
        let gsa = NMEAFormatter.formatGSA(fix: fix)

        let all = gga + rmc + gsv.joined() + gsa
        let bytes = Array(all.utf8)

        clients.removeAll { fd in
            let written = write(fd, bytes, bytes.count)
            if written <= 0 { close(fd); return true }
            return false
        }
        clientCount = clients.count
    }

    func stop() {
        isRunning = false
        clients.forEach { close($0) }
        clients.removeAll()
        if serverFd >= 0 { close(serverFd); serverFd = -1 }
        clientCount = 0
    }
}
