#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif
import Vapor

let port = Int(Environment.get("PORT") ?? "8082") ?? 8082
var env = try Environment.detect()
let app = Application(env)
defer { app.shutdown() }

app.http.server.configuration.hostname = "127.0.0.1"
app.http.server.configuration.port = port

app.get("hello") { _ -> Response in
    var headers = HTTPHeaders()
    headers.add(name: .contentType, value: "application/json; charset=utf-8")
    return Response(
        status: .ok,
        headers: headers,
        body: .init(string: #"{"message":"hello"}"#)
    )
}

try app.run()
