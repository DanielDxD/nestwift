# SPEC-012 — Erros e Problem Details

Fase: 4 (tipos base na Fase 1)  
Módulo: `NestwiftHTTP`  
Dependências: ADR-004, SPEC-004

## Contexto

Erros HTTP tipados com Problem Details (RFC 9457): status, type, title, detail e extensions. Mapeamento padrão para decode, validação, auth e not found. Filters devolvem JSON `application/problem+json`.

## Objetivo / Não-objetivos

**Objetivo**

- Tipo `HTTPError` estável.
- Mapeamentos padrão documentados.
- Serialização Problem Details sem Foundation no core (usar codec).

**Não-objetivos**

- i18n de titles.
- Correlation com sistemas de ticket externos.

## API pública (assinaturas)

```swift
public struct HTTPError: Error, Sendable, Equatable {
    public var status: HTTPResponse.Status
    public var type: String
    public var title: String
    public var detail: String?
    public var instance: String?
    public var extensions: [String: ProblemExtension]

    public static var badRequest: HTTPError { get }
    public static var unauthorized: HTTPError { get }
    public static var forbidden: HTTPError { get }
    public static var notFound: HTTPError { get }
    public static var unprocessableEntity: HTTPError { get }
    public static var internalServerError: HTTPError { get }

    public static func validation(_ issues: [ValidationIssue]) -> HTTPError
}

public enum ProblemExtension: Sendable, Equatable {
    case string(String)
    case int(Int)
    case bool(Bool)
    case array([ProblemExtension])
    case object([String: ProblemExtension])
}

public struct ProblemDetailsEncoder: Sendable {
    public func encode(_ error: HTTPError, into buffer: inout ByteBuffer) throws
}
```

## Comportamento

Mapeamento padrão:

| Falha | Status |
|-------|--------|
| Decode / syntax | 400 |
| Validação | 422 |
| Não encontrado | 404 |
| Guard negou (false) | 403 |
| Guard unauthorized | 401 |
| Não tratado | 500 |

`type` usa URIs estáveis sob namespace Nestwift (ex.: `https://nestwift.dev/problems/not-found`) — host final alinhado ao branding (ADR-009).

## Casos de borda e erros

| Caso | Comportamento |
|------|----------------|
| Detail nil | Campo omitido no JSON |
| Extensions grandes | Sem truncar; cuidado com vazamento de internos em 500 (só detail genérico em prod) |
| Erro de domínio bridge | Módulo converte para HTTPError |

## Impacto em performance

- Encode de erro só no caminho de falha.
- Evitar alocar strings de type/title por request: estáticos para erros comuns.

## Plano de testes

- Cada factory de status.
- Validation agregada.
- Filter global serializa `application/problem+json`.
- 500 não vaza stack em modo produção (flag).

## Critérios de aceite

- [ ] HTTPError + encoder.
- [ ] Mapeamentos padrão cobertos.
- [ ] Integração com pipeline filters.
- [ ] Typed throws nos handlers (ADR-004).

## Perguntas em aberto

- URI base definitiva dos `type`.
- Incluir `traceId` / `requestID` automaticamente nas extensions.
