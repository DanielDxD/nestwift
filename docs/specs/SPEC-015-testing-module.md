# SPEC-015 — Testing module (`overrideProvider`, client in-memory)

Fase: 5  
Módulo: `NestwiftTesting`  
Dependências: SPEC-005 (mecanismo único de override), SPEC-001, SPEC-002, SPEC-006

## Contexto

Ergonomia estilo Nest `Test.createTestingModule`: subir um módulo, sobrescrever providers e, opcionalmente, exercitar HTTP in-memory. **Não** existe segundo sistema de DI — `overrideProvider` delega a `ContainerBuilder` (SPEC-005). `FakeResolver` e `InteractionLog` vivem no core e podem ser usados sem este módulo.

## Objetivo / Não-objetivos

**Objetivo**

- `createTestingModule` + `overrideProvider` + `compile` + `inject`.
- Client HTTP in-memory contra o pipeline compilado (sem socket, ou com socket efêmero documentado).
- Reexport claro das ferramentas de mock do core.

**Não-objetivos**

- Gerar mocks automaticamente.
- Substituir Swift Testing / XCTest.
- Duplicar `FakeResolver` aqui.

## API pública (assinaturas)

```swift
public enum NestwiftTesting {
    public static func createTestingModule(_ root: some Module) -> TestingModuleBuilder
}

public final class TestingModuleBuilder: Sendable {
    @discardableResult
    public func overrideProvider<Service>(
        _ type: Service.Type,
        useValue: Service
    ) -> Self
    @discardableResult
    public func overrideProvider<Service>(
        _ type: Service.Type,
        scope: ProviderScope = .singleton,
        useFactory: @escaping @Sendable (any Resolver) throws -> Service
    ) -> Self
    @discardableResult
    public func partial(_ enabled: Bool = true) -> Self
    public func compile() async throws -> TestingApplication
}

public struct TestingApplication: Sendable {
    public func inject<Service>(_ type: Service.Type) throws -> Service
    public var container: Container { get }
    public func httpClient() -> InMemoryHTTPClient
    public func close() async
}

public struct InMemoryHTTPClient: Sendable {
    public func perform(
        _ request: HTTPRequest,
        body: ByteBuffer = ByteBuffer()
    ) async -> HTTPResponseEnvelope
}

// Reexport / typealias para descoberta:
// FakeResolver, InteractionLog, GraphSnapshot, ContainerError ← NestwiftCore
```

Exemplo:

```swift
let app = try await NestwiftTesting.createTestingModule(AppModule())
    .overrideProvider((any UserRepository).self, useValue: UserRepositoryMock())
    .compile()
let service = try app.inject(UserService.self)
let response = await app.httpClient().perform(HTTPRequest(method: .get, scheme: nil, authority: nil, path: "/users/1"))
await app.close()
```

## Comportamento

1. Builder registra descritores do módulo raiz (mesma regra SPEC-006).
2. `overrideProvider` chama o override do `ContainerBuilder` antes do compile.
3. `compile` valida grafo, sobe lifecycle hooks necessários aos testes, monta router/pipeline se o módulo declara controllers.
4. `inject` → `container.resolve`.
5. `InMemoryHTTPClient` invoca `CompiledPipeline` / router sem TCP (preferencial) ou loopback — preferência: **sem TCP** para velocidade e determinismo.
6. `close` dispara shutdown hooks.

## Casos de borda e erros

| Caso | Comportamento |
|------|----------------|
| Override de token inexistente | `unknownProvider` (mesmo SPEC-005) |
| `partial` + stubs | Igual core |
| HTTP path 404 | Envelope 404 Problem Details |
| inject após close | Erro claro |

## Impacto em performance

- Suíte de testes unitários deve preferir `FakeResolver` (sem boot completo).
- Testing module para wiring e HTTP; custo de boot aceitável em testes de integração.

## Plano de testes

- Override useValue + inject.
- Partial.
- InMemory GET happy path e 404.
- GraphSnapshot `overridden` via `app.container.inspect()`.
- Garantir que `NestwiftTesting` não redefine tipos de erro do core.

## Critérios de aceite

- [ ] Ergonomia documentada no exemplo acima.
- [ ] Um único mecanismo de override (SPEC-005).
- [ ] Client in-memory funcional.
- [ ] FakeResolver usável só com NestwiftCore.

## Perguntas em aberto

- Boot completo de transport NIO nos testes ou sempre in-memory puro.
- Helpers para `InteractionLog` + protocolo mock snippets no CLI (SPEC-019).
