# SPEC-004 — Pipeline (guards, interceptors, pipes, filters)

Fase: 1  
Módulo: `NestwiftHTTP`  
Dependências: SPEC-002, SPEC-003, ADR-004, ADR-005

## Contexto

Cada request atravessa uma cadeia fixa. No Nest a ordem é familiar; em Nestwift a cadeia global + módulo + controller + handler é **mesclada e compilada por rota no startup** em estruturas imutáveis. Rotas sem guards/interceptors pulam o loop.

## Objetivo / Não-objetivos

**Objetivo**

- Definir protocolos `Guard`, `Interceptor`, `Pipe`, `ExceptionFilter`.
- Ordem de execução estável e testável.
- Compilação da cadeia por rota no boot.
- Erros → filter mais específico (handler > controller > módulo > global).

**Não-objetivos**

- Macros `@UseGuards` etc. (SPEC-010); registro manual na metadata.
- Middleware NIO de conexão (fica no transport); aqui é pipeline de aplicação.

## API pública (assinaturas)

```swift
public protocol Guard: Sendable {
    func canActivate(_ context: inout ExecutionContext) async throws(HTTPError) -> Bool
}

public protocol Interceptor: Sendable {
    func intercept(
        _ context: inout ExecutionContext,
        next: () async throws(HTTPError) -> HTTPResponseEnvelope
    ) async throws(HTTPError) -> HTTPResponseEnvelope
}

public protocol Pipe: Sendable {
    associatedtype Input: Sendable
    associatedtype Output: Sendable
    func transform(_ value: Input, context: ExecutionContext) async throws(HTTPError) -> Output
}

public protocol ExceptionFilter: Sendable {
    func catch(_ error: any Error, context: ExecutionContext) async -> HTTPResponseEnvelope?
}

public struct CompiledPipeline: Sendable {
    public func execute(_ context: inout ExecutionContext) async -> HTTPResponseEnvelope
}

public struct PipelineCompiler: Sendable {
    public static func compile(metadata: RouteMetadata, handler: RouteHandler) -> CompiledPipeline
}
```

## Comportamento

Ordem:

```
Guards (na ordem registrada) →
Interceptors before (onion, ordem registro) →
Pipes nos parâmetros →
Handler →
Interceptors after (unwind) →
Serializer/envelope
```

Erros em qualquer etapa → primeiro `ExceptionFilter` que retorna non-nil, do mais específico ao global. Se nenhum tratar, fallback 500 Problem Details (SPEC-012).

Guards: `false` ou throw → 401/403 conforme erro; `false` puro mapeia para 403 por padrão.

Cadeia vazia: `CompiledPipeline` chama o handler direto (sem loops).

Merge de metadata: concatena listas global + módulo + controller + handler (guards/pipes/filters); interceptors em onion na mesma ordem de merge.

## Casos de borda e erros

| Caso | Comportamento |
|------|----------------|
| Guard lança `HTTPError.unauthorized` | Filter/handler de erro → 401 |
| Interceptor não chama `next` | Response do interceptor; handler não roda |
| Pipe falha validação | 400/422 |
| Filter retorna `nil` | Próximo filter na cadeia |
| Dois filters no mesmo nível | Ordem de registro |

## Impacto em performance

- Genéricos / structs concretas no hot path; existenciais só no bootstrap ao montar `CompiledPipeline`.
- Overhead com N guards medido e documentado (SPEC-020).
- Sem alocação de arrays por request: cadeia já em array imutável na rota.

## Plano de testes

- Ordem: registrar log em cada estágio e assertar sequência.
- Rota sem guards: handler chamado sem entrar em loop de guard.
- Interceptor onion (before/after).
- Filter mais específico vence.
- Guard `false` → 403.

## Critérios de aceite

- [ ] Protocolos públicos e `PipelineCompiler`.
- [ ] Ordem documentada e coberta por testes.
- [ ] Merge de níveis na metadata.
- [ ] Fallback de erro não tratado.

## Perguntas em aberto

- Middleware HTTP “clássico” como alias de interceptor ou tipo separado (v1: interceptor cobre).
- Short-circuit de guard com body custom vs só status.
