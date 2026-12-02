#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif
import Hummingbird
import NIOCore

let port = Int(Environment["PORT"] ?? "8081") ?? 8081
let router = Router()
router.get("hello") { _, _ -> EditedResponse<ByteBuffer> in
    .init(
        headers: [.contentType: "application/json; charset=utf-8"],
        response: ByteBuffer(string: #"{"message":"hello"}"#)
    )
}

let app = Application(
    router: router,
    configuration: .init(address: .hostname("127.0.0.1", port: port))
)
try await app.runService()

enum Environment {
    static subscript(_ name: String) -> String? {
        guard let value = getenv(name) else { return nil }
        return String(cString: value)
    }
}
