#if canImport(Darwin)
import Darwin
import Dispatch
#elseif canImport(Glibc)
import Glibc
import Dispatch
#endif
import HTTPTypes
import Logging
import Nestwift

LoggingSystem.bootstrap { label in
    var handler = StreamLogHandler.standardError(label: label)
    handler.logLevel = .info
    return handler
}

let port = Int(Environment.port) ?? 8080

let builder = RouterBuilder()
try builder.add(method: .get, path: RoutePath("/hello")) { _ in
    .json(#"{"message":"hello"}"#)
}
let router = try builder.compile()

let server = HTTPServer(
    configuration: ServerConfiguration(host: "0.0.0.0", port: port),
    router: router
)

let signals = SignalBox(server: server)
signals.install()

// STDERR_FILENO is a constant; C `stderr` is shared mutable state and fails Swift 6.
"SpikeHello listening on http://127.0.0.1:\(port)/hello\n".withCString { line in
    _ = write(STDERR_FILENO, line, strlen(line))
}

try await server.run()

enum Environment {
    static var port: String {
        guard let value = getenv("PORT") else { return "" }
        return String(cString: value)
    }
}

/// Stops the server on SIGINT/SIGTERM so baseline scripts can shut down cleanly.
final class SignalBox: @unchecked Sendable {
    // SAFETY: write-once at launch; signal handlers only call stop().
    private let server: HTTPServer
    private var sources: [DispatchSourceSignal] = []

    init(server: HTTPServer) {
        self.server = server
    }

    func install() {
        signal(SIGINT, SIG_IGN)
        signal(SIGTERM, SIG_IGN)
        for sig in [SIGINT, SIGTERM] {
            let source = DispatchSource.makeSignalSource(signal: sig, queue: .global())
            source.setEventHandler { [server] in
                Task { await server.stop() }
            }
            source.resume()
            sources.append(source)
        }
    }
}
