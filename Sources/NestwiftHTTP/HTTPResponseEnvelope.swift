import HTTPTypes
import NIOCore

/// Minimal HTTP response used by the Phase 0 spike (full ExecutionContext lands in Phase 1).
public struct HTTPResponseEnvelope: Sendable {
    public var status: HTTPResponse.Status
    public var headerFields: HTTPFields
    public var body: ByteBuffer

    public init(
        status: HTTPResponse.Status = .ok,
        headerFields: HTTPFields = HTTPFields(),
        body: ByteBuffer = ByteBuffer()
    ) {
        self.status = status
        self.headerFields = headerFields
        self.body = body
    }

    public static func json(_ utf8Body: String, status: HTTPResponse.Status = .ok) -> HTTPResponseEnvelope {
        var headers = HTTPFields()
        headers[.contentType] = "application/json; charset=utf-8"
        var buffer = ByteBufferAllocator().buffer(capacity: utf8Body.utf8.count)
        buffer.writeString(utf8Body)
        headers[.contentLength] = "\(buffer.readableBytes)"
        return HTTPResponseEnvelope(status: status, headerFields: headers, body: buffer)
    }

    public static func notFound() -> HTTPResponseEnvelope {
        json(#"{"error":"not_found"}"#, status: .notFound)
    }
}
