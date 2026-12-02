# SPEC-011 — Validação (`@Validate`, `@Range`, ...) e DTOs

Fase: 4  
Módulo: `NestwiftHTTP` / `NestwiftMacros`  
Dependências: SPEC-007, SPEC-008, SPEC-010, SPEC-012

## Contexto

Validação declarativa em DTOs após o decode, antes do handler. Erros agregados em Problem Details (422). Macros só após a API manual de validação existir.

## Objetivo / Não-objetivos

**Objetivo**

- Protocolo de validação manual + atributos (`@Validate`, `@Range`, `@Email`, etc.).
- Agregar erros por campo.
- Integrar como pipe no pipeline.

**Não-objetivos**

- Motor de regras remoto / schema JSON Schema completo no v1.
- i18n de mensagens (mensagens em inglês estável; i18n depois).

## API pública (assinaturas)

```swift
public protocol Validator: Sendable {
    associatedtype Value: Sendable
    func validate(_ value: Value, path: String) -> [ValidationIssue]
}

public struct ValidationIssue: Sendable, Equatable {
    public var path: String
    public var code: String
    public var message: String
}

public struct ValidationPipe<T: Validatable>: Pipe {
    public func transform(_ value: T, context: ExecutionContext) async throws(HTTPError) -> T
}

public protocol Validatable: Sendable {
    func validate() -> [ValidationIssue]
}

public macro Validate() = #externalMacro(...)
public macro Range<T: Comparable>(min: T?, max: T?) = #externalMacro(...)
public macro Email() = #externalMacro(...)
public macro NotEmpty() = #externalMacro(...)
```

## Comportamento

1. Decode → `validate()` → se issues ≠ vazio → `HTTPError` 422 com extensions dos issues.
2. Validators compostos rodam todos (não fail-fast), para reportar o máximo de erros.
3. Macro gera `validate()` a partir das anotações.

## Casos de borda e erros

| Caso | Comportamento |
|------|----------------|
| DTO sem Validatable | Pipe não aplicado |
| Nested DTO | Paths `/address/zip` |
| Range invertido min>max | Diagnostic no macro |

## Impacto em performance

- Validação só em inputs; custo proporcional ao número de campos.
- Sem reflexão no hot path.

## Plano de testes

- Range, NotEmpty, Email.
- Agregação de múltiplos issues.
- Nested paths.
- Integração pipe → 422 Problem Details.

## Critérios de aceite

- [ ] Validatable manual + pipe.
- [ ] Macros geram validate equivalente.
- [ ] 422 com lista de issues.

## Perguntas em aberto

- Catálogo inicial de validators (fechar lista curta no PR da Fase 4).
- Compatibilidade com OpenAPI constraints (SPEC-016).
