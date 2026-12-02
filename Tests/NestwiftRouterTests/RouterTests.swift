import HTTPTypes
import NestwiftCore
import NestwiftHTTP
import NestwiftRouter
import Testing

@Suite("Router")
struct RouterTests {
    @Test("matches static path")
    func matchesStatic() async throws {
        let builder = RouterBuilder()
        try builder.add(method: .get, path: RoutePath("/hello")) { _ in
            .json(#"{"message":"hello"}"#)
        }
        let router = try builder.compile()
        let match = router.match(method: .get, path: "/hello")
        #expect(match != nil)
        let response = await match!.handler(match!.params)
        #expect(response.status == .ok)
    }

    @Test("canonicalizes trailing slash")
    func trailingSlash() async throws {
        let builder = RouterBuilder()
        try builder.add(method: .get, path: RoutePath("/hello/")) { _ in
            .json(#"{"ok":true}"#)
        }
        let router = try builder.compile()
        #expect(router.match(method: .get, path: "/hello") != nil)
        #expect(router.match(method: .get, path: "/hello/") != nil)
    }

    @Test("captures path parameters")
    func pathParams() async throws {
        let builder = RouterBuilder()
        try builder.add(method: .get, path: RoutePath("/users/:id")) { params in
            let id = params["id"].map(String.init) ?? ""
            return .json("{\"id\":\"\(id)\"}")
        }
        let router = try builder.compile()
        let match = try #require(router.match(method: .get, path: "/users/42"))
        #expect(match.params["id"] == "42")
        let response = await match.handler(match.params)
        #expect(response.status == .ok)
    }

    @Test("static segment beats parameter")
    func staticBeatsParam() async throws {
        let builder = RouterBuilder()
        try builder.add(method: .get, path: RoutePath("/users/:id")) { _ in
            .json(#"{"kind":"param"}"#)
        }
        try builder.add(method: .get, path: RoutePath("/users/me")) { _ in
            .json(#"{"kind":"static"}"#)
        }
        let router = try builder.compile()
        let match = try #require(router.match(method: .get, path: "/users/me"))
        let response = await match.handler(match.params)
        let body = response.body.getString(at: response.body.readerIndex, length: response.body.readableBytes)
        #expect(body == #"{"kind":"static"}"#)
    }

    @Test("miss returns nil")
    func miss() async throws {
        let builder = RouterBuilder()
        try builder.add(method: .get, path: RoutePath("/hello")) { _ in .json("{}") }
        let router = try builder.compile()
        #expect(router.match(method: .get, path: "/missing") == nil)
        #expect(router.match(method: .post, path: "/hello") == nil)
    }

    @Test("duplicate route fails at compile registration")
    func duplicate() throws {
        let builder = RouterBuilder()
        try builder.add(method: .get, path: RoutePath("/hello")) { _ in .json("{}") }
        #expect(throws: NestwiftError.self) {
            try builder.add(method: .get, path: RoutePath("/hello")) { _ in .json("{}") }
        }
    }

    @Test("invalid path is rejected")
    func invalidPath() {
        #expect(throws: NestwiftError.self) {
            _ = try RoutePath("hello")
        }
        #expect(throws: NestwiftError.self) {
            _ = try RoutePath("/users/::id")
        }
    }

    @Test("group prefix composes paths")
    func groups() async throws {
        let builder = RouterBuilder()
        try builder.group(prefix: RoutePath("/api")) { api in
            try api.add(method: .get, path: RoutePath("/hello")) { _ in
                .json(#"{"group":true}"#)
            }
        }
        let router = try builder.compile()
        #expect(router.match(method: .get, path: "/api/hello") != nil)
    }
}
