# SPEC-005 — Container de DI (registro, escopos, resolução, ciclos, exports, mocks)

Fase: 1  
Módulo: `NestwiftCore`  
Dependências: ADR-003, ADR-007  
Relacionadas: SPEC-006 (módulos), SPEC-015 (ergonomia de testing)

## Contexto

O container valida o grafo no boot (opção B, ADR-003), resolve singletons e expõe factories de escopo `request`. Testes unitários precisam substituir providers **sem** um segundo sistema de DI: o mesmo `ContainerBuilder` oferece `override`, `partial`, `FakeResolver`, `GraphSnapshot` e `InteractionLog`. SPEC-015 apenas envelopa essa API.

## Objetivo / Não-objetivos

**Objetivo**

- Registro manual de descritores, ordenação topológica, detecção de ciclos e faltas.
- Escopos `singleton` e `request` (contexto explícito, sem `@TaskLocal` no hot path).
- Regras de visibilidade preparadas para exports (validadas plenamente com SPEC-006).
- Ferramentas de mock/stub no core, usáveis sem HTTP e sem `NestwiftTesting`.

**Não-objetivos**

- `forwardRef` / dependências circulares.
- Tokens string / multi-binding arbitrário no v1.
- Geração automática de mocks por reflexão.
- Macros `@Injectable` (SPEC-009).

## API pública (assinaturas)

```swift
public struct ProviderToken<Service>: Hashable, Sendable {
    public init(_ type: Service.Type)
}

public enum ProviderScope: Sendable {
    case singleton
    case request
}

public struct ProviderDescriptor: Sendable {
    public var token: AnyProviderToken
    public var scope: ProviderScope
    public var dependencies: [AnyProviderToken]
    public var factory: @Sendable (any Resolver) throws -> Any
    public var isOverride: Bool

    public static func type<Service>(
        _ type: Service.Type,
        scope: ProviderScope = .singleton,
        dependencies: [AnyProviderToken],
        factory: @escaping @Sendable (any Resolver) throws -> Service
    ) -> ProviderDescriptor

    public static func value<Service>(
        _ type: Service.Type,
        _ value: Service,
        scope: ProviderScope = .singleton
    ) -> ProviderDescriptor

    public static func factory<Service>(
        _ type: Service.Type,
        scope: ProviderScope = .singleton,
        dependencies: [AnyProviderToken] = [],
        factory: @escaping @Sendable (any Resolver) throws -> Service
    ) -> ProviderDescriptor
}

public protocol Resolver: Sendable {
    func resolve<Service>(_ token: ProviderToken<Service>) throws -> Service
    func resolve<Service>(_ token: ProviderToken<Service>, context: RequestScopeContext) throws -> Service
}

public struct RequestScopeContext: Sendable {
    public init()
}

public final class ContainerBuilder: Sendable {
    public init()
    @discardableResult
    public func register(_ descriptor: ProviderDescriptor) throws -> Self
    @discardableResult
    public func override(_ descriptor: ProviderDescriptor) throws -> Self
    @discardableResult
    public func overrideProvider<Service>(
        _ type: Service.Type,
        useValue: Service
    ) throws -> Self
    @discardableResult
    public func overrideProvider<Service>(
        _ type: Service.Type,
        scope: ProviderScope = .singleton,
        useFactory: @escaping @Sendable (any Resolver) throws -> Service
    ) throws -> Self
    /// Monta um grafo só com o que foi registrado/stubado; tokens faltando → erro só no resolve.
    @discardableResult
    public func partial(_ enabled: Bool = true) -> Self
    public func compile() throws -> Container
}

public struct Container: Resolver, Sendable {
    public func resolve<Service>(_ token: ProviderToken<Service>) throws -> Service
    public func resolve<Service>(_ token: ProviderToken<Service>, context: RequestScopeContext) throws -> Service
    public func inspect() -> GraphSnapshot
}

public struct GraphSnapshot: Sendable, Equatable {
    public struct Node: Sendable, Equatable {
        public var tokenLabel: String
        public var scope: ProviderScope
        public var overridden: Bool
        public var dependencies: [String]
    }
    public var nodes: [Node]
}

/// Stub isolado para testar o `make(resolver:)` de um único provider sem boot do módulo.
public struct FakeResolver: Resolver, Sendable {
    public init()
    public mutating func stub<Service>(_ type: Service.Type, value: Service)
    public mutating func stub<Service>(
        _ type: Service.Type,
        factory: @escaping @Sendable (any Resolver) throws -> Service
    )
    public func resolve<Service>(_ token: ProviderToken<Service>) throws -> Service
    public func resolve<Service>(_ token: ProviderToken<Service>, context: RequestScopeContext) throws -> Service
}

/// Log de interações Sendable para doubles escritos à mão.
public actor InteractionLog<Value: Sendable> {
    public init()
    public func record(_ value: Value)
    public func recorded() -> [Value]
}

public enum ContainerError: Error, Sendable, Equatable {
    case missing(token: String, requiredBy: String)
    case cycle(path: [String])
    case notExported(token: String, importer: String)
    case unknownProvider(token: String)
    case duplicate(token: String)
    case missingStub(token: String)
}
```

Conveniência para testes de um provider:

```swift
protocol UserRepository: Sendable {
    func find(_ id: UUID) async throws -> User?
}

struct UserService: Sendable {
    let repo: any UserRepository
    static let dependencies: [AnyProviderToken] = [ProviderToken((any UserRepository).self).erase()]
    static func make(resolver: any Resolver) throws -> UserService {
        try UserService(repo: resolver.resolve(ProviderToken((any UserRepository).self)))
    }
}

// Unitário sem módulo:
var fake = FakeResolver()
fake.stub((any UserRepository).self, value: UserRepositoryMock())
let service = try UserService.make(resolver: fake)

// Módulo com override (mesmo mecanismo que SPEC-015 envelopa):
let container = try ContainerBuilder()
    .register(/* descritores do AppModule */)
    .overrideProvider((any UserRepository).self, useValue: UserRepositoryMock())
    .compile()
let service2 = try container.resolve(ProviderToken(UserService.self))
```

## Comportamento

### Registro e compile

1. `register` adiciona descritor; token duplicado → `duplicate`.
2. `override` / `overrideProvider` substitui descritor **antes** de `compile()`. Marca `isOverride = true`.
3. `useValue` zera dependências daquele nó; quem depende dele continua no grafo e recebe o substituto.
4. Override de token **ausente** → `unknownProvider`, salvo `partial(true)`, que permite grafo só de stubs registrados.
5. `compile()`: ordenação topológica; ciclo → `cycle(path)` com caminho `A -> B -> A`; dependência faltando → `missing`; dependência não exportada (quando módulos ligados, SPEC-006) → `notExported`.
6. Singletons materializados no compile (ou lazy na primeira resolve — implementação escolhe lazy se lifecycle hooks exigirem; documentar). Preferência v1: **lazy na primeira resolve** após validação do grafo, para facilitar override e hooks.

### Resolução

- `resolve(token)`: só singleton (ou factory singleton). Request-scoped sem context → erro de uso.
- `resolve(token, context:)`: cache por context para escopo `request`; singleton ignora context e devolve a instância única.

### FakeResolver

- `stub(value:)` / `stub(factory:)`.
- `resolve` de token não stubado → `missingStub`.
- Não chama factories originais do módulo; serve para unitar um `make(resolver:)`.

### GraphSnapshot

- `inspect()` após compile: nós, dependências, escopo, flag `overridden`.
- Usado nos testes do próprio container e em asserts de wiring.

### InteractionLog

- `actor` para doubles manuais registrarem chamadas sem `@unchecked Sendable`.
- Framework **não** gera o mock; o teste escreve `struct UserRepositoryMock: UserRepository`.

### Escopo request e armadilha de `useValue`

- `overrideProvider(..., useValue:)` em token `request` entrega **a mesma instância** a todos os contexts (documentado).
- Teste correto de request scope: `useFactory` invocada em cada `resolve(_:context:)`.

## Casos de borda e erros

| Caso | Erro / comportamento |
|------|----------------------|
| Ciclo A→B→A | `cycle(["A","B","A"])` |
| Dependência não registrada | `missing` |
| Override sem registro prévio | `unknownProvider` |
| Override em `partial` | permitido |
| Stub faltando no FakeResolver | `missingStub` |
| Duplicate register | `duplicate` |
| Resolve request sem context | erro de uso (mensagem clara) |
| Provider não exportado | `notExported` (com SPEC-006) |

## Impacto em performance

- Hot path após boot: leitura de referência singleton; sem busca dinâmica cara.
- Existenciais (`any Resolver`) no bootstrap e factories; evitar no loop HTTP além do necessário.
- `inspect()` só para testes/diagnóstico; não no hot path.

## Plano de testes

1. Registro simples e resolve singleton.
2. Ciclo detectado com path completo.
3. Dependência faltando.
4. Override por `useValue`: consumidor recebe mock; factory original não roda.
5. Override por `useFactory`.
6. Override de token ausente falha; com `partial` compila.
7. `partial` + resolve de token nunca stubado → `missing` / falha no resolve.
8. Request scope: factory chamada por context; `useValue` compartilhado (teste de documentação da armadilha).
9. `GraphSnapshot` marca `overridden == true`.
10. `FakeResolver` não chama factory original; `missingStub` quando omisso.
11. `InteractionLog` preserva ordem das chamadas.
12. Concorrência: resolves singleton Sendable a partir de várias tasks.

## Critérios de aceite

- [ ] API de builder/container/FakeResolver conforme assinaturas.
- [ ] Ciclos e faltas falham no boot com mensagem acionável.
- [ ] Um único mecanismo de override (reusado por SPEC-015).
- [ ] Sem `@TaskLocal` no hot path.
- [ ] Sem `forwardRef`.
- [ ] Testes da lista acima passando na Fase 1.
- [ ] Zero `@unchecked Sendable` injustificado (ADR-007).

## Perguntas em aberto

- Materialização eager vs lazy dos singletons no compile (hooks OnModuleInit influenciam — SPEC-006).
- Multi-binding / “inject all of type” no v1.1.
- Erasure exato de `AnyProviderToken` (enum vs type eraser struct).
