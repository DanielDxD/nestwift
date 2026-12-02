import Benchmark
import HTTPTypes
import Nestwift

// package-benchmark registers benchmarks via this global; safe for the harness.
nonisolated(unsafe) let benchmarks: @Sendable () -> Void = {
    let builder = RouterBuilder()
    try! builder.add(method: .get, path: RoutePath("/hello")) { _ in
        .json(#"{"message":"hello"}"#)
    }
    try! builder.add(method: .get, path: RoutePath("/users/:id")) { params in
        let id = params["id"].map(String.init) ?? ""
        return .json("{\"id\":\"\(id)\"}")
    }
    let router = try! builder.compile()

    Benchmark("Router.match static /hello") { benchmark in
        for _ in benchmark.scaledIterations {
            blackHole(router.match(method: .get, path: "/hello"))
        }
    }

    Benchmark("Router.match param /users/:id") { benchmark in
        for _ in benchmark.scaledIterations {
            blackHole(router.match(method: .get, path: "/users/42"))
        }
    }
}
