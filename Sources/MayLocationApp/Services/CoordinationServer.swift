import Foundation
import MayCore

actor CoordinationServer {
    private var serverFd: Int32 = -1
    private var clients: [Int32: pid_t] = [:]
    private var isRunning = false

    func start(for pid: pid_t) throws -> String {
        let path = "/tmp/maylocation-\(pid)"
        unlink(path)

        serverFd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard serverFd >= 0 else { throw CoordError.socketFailed }

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        withUnsafeMutablePointer(to: &addr.sun_path) { ptr in
            ptr.withMemoryRebound(to: CChar.self, capacity: 104) { buf in
                _ = path.withCString { strncpy(buf, $0, 103) }
            }
        }

        let bindResult = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                bind(serverFd, sockPtr, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard bindResult == 0 else { throw CoordError.bindFailed }
        listen(serverFd, 5)
        isRunning = true

        Task.detached { [weak self] in
            await self?.acceptLoop()
        }

        return path
    }

    func broadcast(_ msg: MayMessage) {
        guard let data = try? WireCodec.encode(msg) else { return }
        let bytes = [UInt8](data)
        for (fd, _) in clients {
            _ = write(fd, bytes, bytes.count)
        }
    }

    func stop() {
        isRunning = false
        for (fd, _) in clients { close(fd) }
        clients.removeAll()
        if serverFd >= 0 { close(serverFd); serverFd = -1 }
    }

    var connectedCount: Int { clients.count }

    private func acceptLoop() {
        while isRunning {
            var clientAddr = sockaddr_un()
            var clientLen = socklen_t(MemoryLayout<sockaddr_un>.size)
            let clientFd = withUnsafeMutablePointer(to: &clientAddr) { ptr in
                ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                    accept(serverFd, sockPtr, &clientLen)
                }
            }
            guard clientFd >= 0 else { continue }
            clients[clientFd] = 0
        }
    }

    enum CoordError: Error {
        case socketFailed, bindFailed
    }
}
