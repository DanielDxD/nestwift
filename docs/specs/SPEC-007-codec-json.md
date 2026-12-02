# SPEC-007 — Codec JSON zero-copy

Fase: 4  
Módulo: `NestwiftCodec`  
Dependências: ADR-002, ADR-006, SPEC-002, SPEC-012

## Contexto

JSON no hot path deve operar sobre `ByteBuffer`, sem `JSONDecoder` do Foundation e sem reflexão. Macros (ADR-006) geram encode/decode equivalente ao manual; a API do codec é manual primeiro.

## Objetivo / Não-objetivos

**Objetivo**

- Decode/encode JSON ↔ `ByteBuffer`.
- Limites de tamanho e erros mapeáveis para 400/422.
- Contrato usável por handlers e pela futura macro.

**Não-objetivos**

- Implementar a macro nesta spec (só o protocolo e um encoder/decoder de referência).
- Foundation no módulo codec.
- GraphQL.

## API pública (assinaturas)

```swift
public protocol HTTPBodyDecoder: Sendable {
    func decode<T: JSONDecodable>(_ type: T.Type, from buffer: ByteBuffer) throws(CodecError) -> T
}

public protocol HTTPBodyEncoder: Sendable {
    func encode<T: JSONEncodable>(_ value: T, into buffer: inout ByteBuffer) throws(CodecError)
}

public protocol JSONDecodable: Sendable {
    init(json: JSONValue) throws(CodecError)
}

public protocol JSONEncodable: Sendable {
    func encodeJSON() throws(CodecError) -> JSONValue
}

public enum CodecError: Error, Sendable, Equatable {
    case syntax(offset: Int, message: String)
    case typeMismatch(expected: String, path: String)
    case missingField(path: String)
    case bodyTooLarge(max: Int)
    case emptyBody
}

public struct JSONCodec: HTTPBodyDecoder, HTTPBodyEncoder, Sendable {
    public var maxBytes: Int
    public init(maxBytes: Int = 1_048_576)
}
```

## Comportamento

1. Decode falha em JSON inválido → `syntax`.
2. Campo faltando / tipo errado → path em JSON Pointer-like (`/user/email`).
3. Buffer maior que `maxBytes` → `bodyTooLarge` (também enforced no transport).
4. Encode escreve direto no `ByteBuffer` reutilizável.
5. Content-Type `application/json` seleciona este codec no pipeline.

## Casos de borda e erros

| Caso | Comportamento |
|------|----------------|
| Body vazio em POST JSON | `emptyBody` → 400 |
| Número fora do range do destino | `typeMismatch` |
| UTF-8 inválido | `syntax` |
| Nested arrays profundas | Limite de profundidade configurável (default documentado) |

## Impacto em performance

- Benchmark obrigatório vs `JSONDecoder` (SPEC-020).
- Meta: menos alocações por decode de DTO típico (payload fixture).

## Plano de testes

- Round-trip structs simples e aninhadas.
- Erros com path.
- Limite de tamanho.
- Sem import Foundation no target de teste do codec core.

## Critérios de aceite

- [ ] API manual estável.
- [ ] Erros acionáveis com path.
- [ ] Benchmark comparado documentado.
- [ ] Sem Foundation.

## Perguntas em aberto

- Representação intermediária `JSONValue` vs decode streaming direto em T.
- Suporte a `Date` / formatação ISO8601 no v1 do codec.
