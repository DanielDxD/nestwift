/// Path parameters captured during route match. Values are substrings of the request path when possible.
public struct MatchedParams: Sendable {
    private let storage: [String: Substring]

    public init(_ storage: [String: Substring] = [:]) {
        self.storage = storage
    }

    public subscript(_ name: String) -> Substring? {
        storage[name]
    }

    public var isEmpty: Bool { storage.isEmpty }
}
