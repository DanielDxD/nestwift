import HTTPTypes
import NestwiftCore
import NestwiftHTTP

public typealias RouteHandlerBox = @Sendable (MatchedParams) async -> HTTPResponseEnvelope

public struct RouteMatch: Sendable {
    public let handler: RouteHandlerBox
    public let params: MatchedParams
}

/// Immutable router produced by `RouterBuilder.compile()`.
public struct Router: Sendable {
    private let root: Node

    fileprivate init(root: Node) {
        self.root = root
    }

    public func match(method: HTTPRequest.Method, path: String) -> RouteMatch? {
        let canonical = RoutePath.canonicalize(path)
        let parts: [Substring]
        if canonical == "/" {
            parts = []
        } else {
            parts = canonical.split(separator: "/", omittingEmptySubsequences: true)
        }
        var params: [String: Substring] = [:]
        guard let handler = Self.lookup(
            node: root,
            method: method,
            parts: parts,
            index: 0,
            params: &params
        ) else {
            return nil
        }
        return RouteMatch(handler: handler, params: MatchedParams(params))
    }

    private static func lookup(
        node: Node,
        method: HTTPRequest.Method,
        parts: [Substring],
        index: Int,
        params: inout [String: Substring]
    ) -> RouteHandlerBox? {
        if index == parts.count {
            return node.handlers[MethodKey(method)]
        }

        let part = parts[index]

        // Static segments win over parameters.
        if let child = node.staticChildren[String(part)] {
            if let found = lookup(node: child, method: method, parts: parts, index: index + 1, params: &params) {
                return found
            }
        }

        if let param = node.paramChild {
            params[param.name] = part
            if let found = lookup(node: param.node, method: method, parts: parts, index: index + 1, params: &params) {
                return found
            }
            params[param.name] = nil
        }

        return nil
    }
}

// MARK: - Builder

public final class RouterBuilder: @unchecked Sendable {
    // SAFETY: mutated only during boot on a single task; `compile()` publishes an immutable Router.
    private let root = Node()
    private var registered: Set<String> = []

    public init() {}

    @discardableResult
    public func add(
        method: HTTPRequest.Method,
        path: RoutePath,
        handler: @escaping RouteHandlerBox
    ) throws -> Self {
        let key = "\(method.rawValue) \(path.canonical)"
        guard registered.insert(key).inserted else {
            throw NestwiftError.duplicateRoute(method: method.rawValue, path: path.canonical)
        }

        var node = root
        for segment in path.segments {
            switch segment {
            case .staticSegment(let value):
                if node.staticChildren[value] == nil {
                    node.staticChildren[value] = Node()
                }
                node = node.staticChildren[value]!
            case .parameter(let name):
                if let existing = node.paramChild {
                    guard existing.name == name else {
                        throw NestwiftError.boot(
                            "Conflicting parameter names at the same position: ':\(existing.name)' vs ':\(name)' on \(path.canonical)"
                        )
                    }
                    node = existing.node
                } else {
                    let child = Node()
                    node.paramChild = (name, child)
                    node = child
                }
            }
        }

        let methodKey = MethodKey(method)
        guard node.handlers[methodKey] == nil else {
            throw NestwiftError.duplicateRoute(method: method.rawValue, path: path.canonical)
        }
        node.handlers[methodKey] = handler
        return self
    }

    @discardableResult
    public func group(prefix: RoutePath, _ build: (RouterBuilder) throws -> Void) throws -> Self {
        let nested = RouterBuilder()
        try build(nested)
        for route in nested.flatten() {
            let combined = try RoutePath(join(prefix: prefix.canonical, suffix: route.path.canonical))
            try add(method: route.method, path: combined, handler: route.handler)
        }
        return self
    }

    public func compile() throws -> Router {
        Router(root: root)
    }

    private struct FlatRoute {
        var method: HTTPRequest.Method
        var path: RoutePath
        var handler: RouteHandlerBox
    }

    private func flatten() -> [FlatRoute] {
        var result: [FlatRoute] = []
        func walk(_ node: Node, segments: [RoutePath.Segment]) {
            for (methodKey, handler) in node.handlers {
                if let path = try? RoutePath(pathString(from: segments)) {
                    result.append(FlatRoute(method: methodKey.method, path: path, handler: handler))
                }
            }
            for (name, child) in node.staticChildren {
                walk(child, segments: segments + [.staticSegment(name)])
            }
            if let param = node.paramChild {
                walk(param.node, segments: segments + [.parameter(param.name)])
            }
        }
        walk(root, segments: [])
        return result
    }

    private func pathString(from segments: [RoutePath.Segment]) -> String {
        if segments.isEmpty { return "/" }
        return "/" + segments.map { segment in
            switch segment {
            case .staticSegment(let value): return value
            case .parameter(let name): return ":\(name)"
            }
        }.joined(separator: "/")
    }

    private func join(prefix: String, suffix: String) -> String {
        if prefix == "/" { return suffix }
        if suffix == "/" { return prefix }
        return prefix + suffix
    }
}

// MARK: - Internals

private struct MethodKey: Hashable, Sendable {
    let rawValue: String
    let method: HTTPRequest.Method

    init(_ method: HTTPRequest.Method) {
        self.method = method
        self.rawValue = method.rawValue
    }
}

private final class Node: @unchecked Sendable {
    // SAFETY: tree is sealed after RouterBuilder.compile(); Router only reads.
    var staticChildren: [String: Node] = [:]
    var paramChild: (name: String, node: Node)?
    var handlers: [MethodKey: RouteHandlerBox] = [:]
}
