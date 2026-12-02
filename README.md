# Nestwift

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Swift](https://img.shields.io/badge/Swift-6.2+-F05138.svg)](https://swift.org)
[![Platforms](https://img.shields.io/badge/Platforms-macOS%20%7C%20Linux-lightgrey.svg)](docs/adr/ADR-001-toolchain-plataformas.md)
[![Status](https://img.shields.io/badge/Status-Phase%200%20done-green.svg)](docs/roadmap.md)
[![CI](https://img.shields.io/badge/CI-macOS%20%7C%20Linux-lightgrey.svg)](.github/workflows/ci.yml)

**Nest-inspired backend framework for Swift** — modules, dependency injection, controllers, guards, pipes, interceptors, and filters — built for performance, Swift 6 strict concurrency, and fail-early DI.

> Nestwift aims to be faster and safer than typical Vapor-style apps for structured server code: a dependency graph validated at boot, a compiled per-route pipeline, and zero hidden cost on the hot path.

**Project status:** **Phase 0 complete** (package, CI, NIO + radix spike, baselines). Specs and ADRs accepted. [Gate 0](docs/adr/ADR-010-gate-0-diferencial.md): pursue **both** performance and Nest-like ergonomics. The public API below is the **target** shape; Phase 1 ships that API **by hand** before macros.

---

## Why Nestwift?

| Pain today | Nestwift direction |
| ---------- | ------------------ |
| Verbose request decoding and parameter access | Typed handlers with extracted `@Param` / `@Body` (macros after a manual Phase 1) |
| Heavy use of existentials in middleware | Generics and a pipeline compiled per route; existentials mainly at bootstrap |
| Runtime-only DI failures | Graph validated at boot (cycles, missing deps, `imports`/`exports`) |
| Reflection-based `Codable` on the hot path | ByteBuffer-oriented codecs; no Foundation in the core (see [ADR-002](docs/adr/ADR-002-sem-foundation-no-core.md)) |
| Weak testing story for providers | First-class `overrideProvider`, `FakeResolver`, and `GraphSnapshot` ([SPEC-005](docs/specs/SPEC-005-container-di.md), [SPEC-015](docs/specs/SPEC-015-testing-module.md)) |

**Non-goals for v1:** custom ORM, circular DI (`forwardRef`), Windows, GraphQL, microservice transports, SSR.

---

## Requirements

| Item | Version / note |
| ---- | -------------- |
| Swift toolchain | **6.2+** (Swift 6 language mode) |
| Platforms (v1) | **macOS 14+**, **Linux** (Ubuntu 22.04, Amazon Linux 2) |
| Package manager | Swift Package Manager |

See [ADR-001](docs/adr/ADR-001-toolchain-plataformas.md) for toolchain and concurrency policy.

### Install Swift

- **macOS:** [Swift.org](https://www.swift.org/install/) or Xcode with a matching toolchain.
- **Linux:** follow the official [Swift installation guide](https://www.swift.org/install/) for your distro; use the same major version as CI once workflows land.

Verify:

```bash
swift --version
# Expected: Swift 6.2.x (or newer, once documented in Package.swift)
```

---

## Installation

### From source (development)

```bash
git clone https://github.com/<org>/nestwift.git
cd nestwift
swift build
swift test
```

### Run the Phase 0 spike

```bash
swift run SpikeHello
# or: PORT=8080 swift run SpikeHello
curl http://127.0.0.1:8080/hello
# {"message":"hello"}
```

### Reproduce HTTP baselines

Requires [oha](https://github.com/hatoo/oha) (`brew install oha`). Builds Nestwift, Hummingbird, and Vapor hello apps in **release**, then writes [`docs/specs/baselines/`](docs/specs/baselines/):

```bash
./Scripts/run-baseline.sh
# optional: DURATION=15s RUNS=3 CONNECTIONS=50 ./Scripts/run-baseline.sh
```

Router microbench (`package-benchmark`):

```bash
cd Benchmarks
swift package --disable-sandbox benchmark --target RouterBenchmark
```

### As a dependency (intended SwiftPM usage)

After the first tagged release:

```swift
// Package.swift
dependencies: [
    .package(url: "https://github.com/<org>/nestwift.git", from: "0.1.0"),
],
targets: [
    .target(
        name: "MyApp",
        dependencies: [
            .product(name: "Nestwift", package: "nestwift"),
        ]
    ),
]
```

Replace `<org>` with the GitHub organization or user that hosts the repo when it goes public.

---

## Quick start (target API)

Phase 1 validates this shape **without macros**. Phase 2+ generates the same code via `@Injectable`, `@Module`, `@Controller`, etc.

```swift
import Nestwift

@Injectable
struct UserService {
    let repo: UserRepository

    func find(_ id: UUID) async throws(HTTPError) -> User {
        guard let user = try await repo.find(id) else { throw .notFound }
        return user
    }
}

@Controller("/users")
@UseGuards(AuthGuard.self)
struct UserController {
    let service: UserService

    @Get("/:id")
    func find(@Param id: UUID) async throws(HTTPError) -> User {
        try await service.find(id)
    }
}

@Module
struct UserModule: Module {
    var providers: [any Provider] { [UserService.self, UserRepository.self] }
    var controllers: [any Controller.Type] { [UserController.self] }
    var exports: [any Provider] { [UserService.self] }
}

@Module
struct AppModule: Module {
    var imports: [any Module] { [ConfigModule(), DatabaseModule(), UserModule()] }
}

@main
struct Main {
    static func main() async throws {
        let app = try await NestwiftFactory.create(AppModule())
        try await app.listen(port: 3000)
    }
}
```

### Testing providers (design)

One override mechanism in the core container; `NestwiftTesting` only wraps ergonomics:

```swift
let app = try await NestwiftTesting.createTestingModule(AppModule())
    .overrideProvider((any UserRepository).self, useValue: UserRepositoryMock())
    .compile()

let service = try app.inject(UserService.self)
```

For a single provider without booting a module, use `FakeResolver` from `NestwiftCore` ([SPEC-005](docs/specs/SPEC-005-container-di.md)).

---

## Architecture

```
Plugins: OpenAPI, Auth, Queue, WebSocket, Schedule
Macros:  @Module @Injectable @Controller @Get ...
Container (DI): graph, scopes, lifecycle hooks
Request pipeline: guards → interceptors → pipes → handler → filters
Router (radix trie) + Codec (ByteBuffer)
Transport: SwiftNIO + swift-http-types
```

Planned package layout:

| Target | Role |
| ------ | ---- |
| `NestwiftCore` | Module, provider, container, lifecycle |
| `NestwiftHTTP` | Request/response, execution context, pipeline |
| `NestwiftRouter` | Radix trie, route metadata |
| `NestwiftTransport` | SwiftNIO, HTTP/1.1 (HTTP/2 & TLS later) |
| `NestwiftCodec` | JSON/Form/Multipart on `ByteBuffer` |
| `NestwiftMacros` | Optional macros (`swift-syntax`) — **core does not depend on macros** |
| `Nestwift` | Umbrella product |
| `NestwiftTesting` | `overrideProvider`, in-memory HTTP client |
| `NestwiftConfig` / `NestwiftOpenAPI` / `NestwiftAuth` / `NestwiftCLI` | Plugins & DX |

Stack (accepted): SwiftNIO, `swift-http-types`, `swift-service-lifecycle`, `swift-log`, `swift-metrics`, `swift-distributed-tracing`, Swift Testing, `package-benchmark`. Ask before adding dependencies outside that set.

---

## Documentation

| Document | Description |
| -------- | ----------- |
| [Briefing](docs/specs/briefing.md) | Vision, principles, stack, non-goals |
| [Roadmap](docs/roadmap.md) | Checkable phases, gates, PR order |
| [Specs](docs/specs/) | One spec per feature (API, behavior, tests, acceptance) |
| [ADRs](docs/adr/) | Architecture decisions (all accepted for v1 direction) |

**Start reading:** [SPEC-001](docs/specs/SPEC-001-transporte-http.md) (HTTP), [SPEC-003](docs/specs/SPEC-003-router.md) (router), [SPEC-004](docs/specs/SPEC-004-pipeline.md) (pipeline), [SPEC-005](docs/specs/SPEC-005-container-di.md) (DI & test doubles).

Guides for getting started, migration from Vapor/Nest, and recipes ship in **Phase 7** with the CLI and `0.1.0`.

---

## Roadmap (summary)

| Phase | Focus |
| ----- | ----- |
| **0** | Package, CI (macOS/Linux), NIO spike, baseline vs Hummingbird/Vapor — **done** ([ADR-010](docs/adr/ADR-010-gate-0-diferencial.md)) |
| **1** | Core without macros (transport, router, pipeline, DI + mocks) |
| **2** | Modules + `@Injectable` / `@Module` |
| **3** | Controllers & parameter extraction macros |
| **4** | Codec, validation, Problem Details |
| **5** | Config, observability, `NestwiftTesting` |
| **6** | OpenAPI, Auth, WebSocket/SSE, DB adapter |
| **7** | CLI, docs, public benchmarks, `0.1.0` |

Full checklist: [docs/roadmap.md](docs/roadmap.md).

---

## Contributing

Nestwift is built in the open. Contributions are welcome once Phase 0 lands; design feedback on specs/ADRs is welcome **now**.

1. Read the [briefing](docs/specs/briefing.md) and the relevant **SPEC** before coding.
2. Open a branch named after the spec, e.g. `feat/spec-005-container`.
3. Keep the **manual API first**; do not add macros before Gate 1 (Phase 1 API approved).
4. Update the matching spec in the same PR if you change a public API.
5. Use Conventional Commits: `feat:`, `fix:`, `perf:`, `docs:`, `chore:`.
6. PRs should include tests; after Phase 1, benchmarks must not regress past the CI threshold.
7. Swift 6 strict concurrency: **zero warnings**. `@unchecked Sendable` only with a `// SAFETY:` note and ADR-007 rationale.
8. Do not add dependencies outside the briefing stack without discussion.

A fuller `CONTRIBUTING.md` and Code of Conduct will be added with the Phase 0 CI skeleton. Until then, open an issue to discuss scope before large PRs.

### Reporting issues

- Prefer a clear title, reproduction steps, toolchain (`swift --version`), and OS.
- Security-sensitive reports: do not file public issues with exploit details; contact the maintainers privately once a security policy is published.

---

## Versioning

Semantic Versioning while `0.x`: breaking changes may land in minor versions. Public API is whatever the specs document. See [ADR-008](docs/adr/ADR-008-versionamento.md). First tagged release target: **`0.1.0`** (Phase 7).

---

## License

Nestwift is released under the [MIT License](LICENSE).

Copyright © 2026 Daniel Lopes.

---

## Acknowledgments

Inspired by the ergonomics of [NestJS](https://nestjs.com/) and the Swift server ecosystem ([SwiftNIO](https://github.com/apple/swift-nio), Hummingbird, Vapor). Nestwift is an independent project and is not affiliated with NestJS or Vapor.
