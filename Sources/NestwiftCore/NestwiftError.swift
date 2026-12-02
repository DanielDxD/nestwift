/// Boot and configuration errors that must fail early with an actionable message.
public enum NestwiftError: Error, Sendable, Equatable, CustomStringConvertible {
    case boot(String)
    case duplicateRoute(method: String, path: String)
    case invalidPath(String)
    case bindFailed(host: String, port: Int, reason: String)

    public var description: String {
        switch self {
        case .boot(let message):
            return "Nestwift boot error: \(message)"
        case .duplicateRoute(let method, let path):
            return "Duplicate route \(method) \(path). Remove the conflict or change the path pattern."
        case .invalidPath(let message):
            return "Invalid route path: \(message)"
        case .bindFailed(let host, let port, let reason):
            return "Failed to bind \(host):\(port): \(reason)"
        }
    }
}
