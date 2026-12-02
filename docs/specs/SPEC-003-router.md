# SPEC-003 — Router (radix trie, params, grupos, conflitos)

Fase: 1  
Módulo: `NestwiftRouter`  
Dependências: SPEC-002, ADR-005

## Contexto

O router mapeia método + path para um handler e `RouteMetadata`. Precisa de lookup sem alocação no happy path, params tipados, prefixos/grupos e detecção de conflito no boot — nunca em produção na primeira request.

## Objetivo / Não-objetivos

**Objetivo**

- Radix trie imutável após o boot.
- Params de path (`:id`), grupos e prefixos.
- Conflitos de rota detectados no `compile()`.
- Associação de metadata e pipeline compilado por rota.

**Não-objetivos**

- Regex arbitrário em path no v1.
- Host-based routing / virtual hosts.
- Macros de `@Controller` (SPEC-010); registro manual primeiro.

## API pública (assinaturas)

```swift
public struct RoutePath: Hashable, Sendable {
    public init(_ pattern: String) throws
}

public struct ParamName: Hashable, Sendable {
    public let rawValue: String
}

public protocol PathParamConvertible: Sendable {
    init(pathParam: Substring) throws
}

public struct MatchedParams: Sendable {
    public func get<T: PathParamConvertible>(_ name: ParamName, as: T.Type) throws -> T
    public subscript(_ name: ParamName) -> Substring? { get }
}

public struct RouteHandler: Sendable {
    public let metadata: RouteMetadata
    public let invoke: @Sendable (inout ExecutionContext) async throws(HTTPError) -> HTTPResponseEnvelope
}

public final class RouterBuilder: @unchecked Sendable {
    // SAFETY: mutável só durante o boot; publish() congela. Ver ADR-007.
    public init()
    @discardableResult
    public func add(
        method: HTTPRequest.Method,
        path: RoutePath,
        metadata: RouteMetadata,
        handler: @escaping @Sendable (inout ExecutionContext) async throws(HTTPError) -> HTTPResponseEnvelope
    ) throws -> Self
    @discardableResult
    public func group(prefix: RoutePath, _ build: (RouterBuilder) throws -> Void) throws -> Self
    public func compile() throws -> Router
}

public struct Router: Sendable {
    public func match(method: HTTPRequest.Method, path: String) -> RouteMatch?
}

public struct RouteMatch: Sendable {
    public let handler: RouteHandler
    public let params: MatchedParams
}
```

## Comportamento

1. Paths normalizam `/users` e `/users/`; trailing slash política: **canônica sem** trailing slash (exceto `/`).
2. Segmentos estáticos e paramétricos (`:id`) no trie.
3. `compile()` detecta ambiguidade (ex.: `/users/:id` vs `/users/:userId` no mesmo método = conflito de mesma forma; `/users/me` estático ganha sobre param se ambos existirem — documentar ordem: estático > param).
4. Lookup retorna `RouteMatch` ou `nil` (→ 404 no pipeline).
5. Params expostos como `Substring` zero-copy sobre o path original quando possível; conversão tipada via `PathParamConvertible`.

## Casos de borda e erros

| Caso | Comportamento |
|------|----------------|
| Rota duplicada (mesmo método+padrão) | Erro de boot com ambas as origens |
| Param malformado no pattern (`::id`) | Erro na construção de `RoutePath` |
| Conversão tipada falha | Pipe/handler → 400 (SPEC-004/012) |
| Método diferent, mesmo path | Rotas distintas |
| Catch-all `*` | Fora do v1 |

## Impacto em performance

- Trie imutável; lookup sem alocação no caminho estático.
- Evitar `String` intermediária; trabalhar em UTF-8 / substrings.
- Benchmark: lookups/s e alocações por match (SPEC-020).

## Plano de testes

- Estático, param, grupo aninhado.
- Conflito duplicado falha no compile.
- Precedência estático vs param.
- Match miss → nil.
- `PathParamConvertible` para `UUID` e `Int`.

## Critérios de aceite

- [ ] Trie + compile com detecção de conflito.
- [ ] Grupos/prefixos.
- [ ] Params tipados testados.
- [ ] Sem alocação evitável no lookup estático (medido).

## Perguntas em aberto

- Política final de trailing slash (redirect vs normalize silencioso).
- Suporte a wildcards em v1.1.
