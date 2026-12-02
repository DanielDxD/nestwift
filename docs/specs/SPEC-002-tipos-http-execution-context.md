# SPEC-002 — Tipos HTTP e `ExecutionContext`

Fase: 1  
Módulo: `NestwiftHTTP`  
Dependências: ADR-002, ADR-004, ADR-005, SPEC-001

## Contexto

O pipeline, router e handlers precisam de tipos HTTP estáveis sem Foundation. `swift-http-types` cobre request/response; Nestwift adiciona envelope de body, contexto de execução por request e metadados de rota já compilados.

## Objetivo / Não-objetivos

**Objetivo**

- Modelar request/response, body e `ExecutionContext` usados pelo pipeline.
- Expor `RouteMetadata` imutável (ADR-005) no contexto.
- Manter `RequestContext` / `ExecutionContext` pequenos (struct).

**Não-objetivos**

- Parsing de multipart/query (SPEC-008).
- Serialização JSON (SPEC-007).
- Implementação do transport.

## API pública (assinaturas)

```swift
import HTTPTypes
import NIOCore

public struct HTTPResponseEnvelope: Sendable {
    public var response: HTTPResponse
    public var body: ByteBuffer
}

public struct RequestContext: Sendable {
    public let requestID: String
    public var userInfo: RequestUserInfo
}

public struct RequestUserInfo: Sendable {
    public init()
    public subscript<K: RequestUserInfoKey>(key: K.Type) -> K.Value? { get set }
}

public protocol RequestUserInfoKey: Sendable {
    associatedtype Value: Sendable
}

public struct ExecutionContext: Sendable {
    public let request: HTTPRequest
    public let body: ByteBuffer
    public let route: RouteMetadata
    public var requestContext: RequestContext

    public func resolve<T>(_ token: ProviderToken<T>) throws -> T
}

public struct RouteMetadata: Sendable {
    public let method: HTTPRequest.Method
    public let path: String
    public let name: String?
    public let guards: [GuardRegistration]
    public let interceptors: [InterceptorRegistration]
    public let pipes: [PipeRegistration]
    public let filters: [FilterRegistration]
    public let extensions: RouteMetadataBag
}

public struct RouteMetadataBag: Sendable {
    public subscript<K: RouteMetadataKey>(key: K.Type) -> K.Value? { get set }
}

public protocol RouteMetadataKey: Sendable {
    associatedtype Value: Sendable
}
```

## Comportamento

1. Transport monta `HTTPRequest` + `ByteBuffer` e um `RequestContext` com `requestID` único por request.
2. Router anexa `RouteMetadata` e cria `ExecutionContext`.
3. Pipeline e handler leem só o contexto; não acessam channel NIO diretamente.
4. `resolve` no contexto só para providers de escopo `request` (singleton vem do container já materializado — SPEC-005).
5. `userInfo` / extensions usam keys tipadas; sem `Any` no API público estável.

## Casos de borda e erros

| Caso | Comportamento |
|------|----------------|
| Rota sem metadata extensions | Bag vazio; leitura retorna `nil` |
| Mutação de `userInfo` em interceptor | Visível para o restante da cadeia na mesma request |
| `resolve` de token singleton via context | Permitido como conveniência; implementação delega ao container |
| Body vazio | `ByteBuffer` vazio, não `nil` |

## Impacto em performance

- Structs; evitar classes no contexto.
- Sem cópia do body entre estágios (passar buffer por valor COW / ownership documentado).
- `requestID` barato (UUID string ou gerador lock-free — decisão na implementação).

## Plano de testes

- Round-trip envelope response.
- Keys tipadas em `userInfo` e `RouteMetadataBag` isoladas por tipo.
- Contexto imutável em `request`/`route`; mutável só em `requestContext`.
- Sendable: compila em Swift 6 strict.

## Critérios de aceite

- [ ] Tipos públicos documentados e sem Foundation.
- [ ] `ExecutionContext` usável por guards/interceptors/handler.
- [ ] `RouteMetadata` carrega cadeias mescladas (SPEC-004).
- [ ] Testes de keys tipadas.

## Perguntas em aberto

- Formato exato de `requestID` (ULID vs UUID).
- Se body será `ByteBuffer` único ou stream abstrato na v1 (v1: buffer único até o limite).
