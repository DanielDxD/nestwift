import NestwiftCore

/// Parsed route pattern. Trailing slashes are stripped except for `/`.
public struct RoutePath: Hashable, Sendable, CustomStringConvertible {
    public enum Segment: Hashable, Sendable {
        case staticSegment(String)
        case parameter(String)
    }

    public let segments: [Segment]
    public let canonical: String

    public init(_ pattern: String) throws {
        let trimmed = Self.canonicalize(pattern)
        guard !trimmed.isEmpty else {
            throw NestwiftError.invalidPath("path must not be empty")
        }
        guard trimmed.first == "/" else {
            throw NestwiftError.invalidPath("path must start with '/'")
        }

        if trimmed == "/" {
            self.segments = []
            self.canonical = "/"
            return
        }

        var parsed: [Segment] = []
        let parts = trimmed.split(separator: "/", omittingEmptySubsequences: true)
        for part in parts {
            let piece = String(part)
            if piece.hasPrefix(":") {
                let name = String(piece.dropFirst())
                guard !name.isEmpty, !name.contains(":"), !name.contains("/") else {
                    throw NestwiftError.invalidPath("invalid parameter segment '\(piece)'")
                }
                parsed.append(.parameter(name))
            } else if piece.contains(":") {
                throw NestwiftError.invalidPath("malformed segment '\(piece)'")
            } else {
                parsed.append(.staticSegment(piece))
            }
        }
        self.segments = parsed
        self.canonical = "/" + parsed.map { segment in
            switch segment {
            case .staticSegment(let value): return value
            case .parameter(let name): return ":\(name)"
            }
        }.joined(separator: "/")
    }

    public var description: String { canonical }

    public static func canonicalize(_ raw: String) -> String {
        guard raw != "/" else { return "/" }
        var value = raw
        while value.count > 1, value.hasSuffix("/") {
            value.removeLast()
        }
        return value
    }
}
