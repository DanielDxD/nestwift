# SPEC-008 — Form / Multipart / Query

Fase: 4  
Módulo: `NestwiftCodec` / `NestwiftHTTP`  
Dependências: SPEC-002, SPEC-007, SPEC-012

## Contexto

Além de JSON, APIs precisam de query strings, `application/x-www-form-urlencoded` e multipart (uploads). Extração tipada alimenta `@Query` / `@Body` (SPEC-010) e validação (SPEC-011).

## Objetivo / Não-objetivos

**Objetivo**

- Parse de query e form urlencoded para mapas tipados.
- Multipart com limite de partes e tamanho.
- Erros → 400/422 via Problem Details.

**Não-objetivos**

- Streaming de arquivo para disco (pode ser extensão); v1: buffer em memória até o limite.
- Macros de parâmetro (SPEC-010).

## API pública (assinaturas)

```swift
public struct QueryDecoder: Sendable {
    public func decode<T: FormDecodable>(_ type: T.Type, from query: String) throws(CodecError) -> T
}

public struct FormURLEncoderDecoder: Sendable {
    public func decode<T: FormDecodable>(_ type: T.Type, from buffer: ByteBuffer) throws(CodecError) -> T
}

public protocol FormDecodable: Sendable {
    init(fields: FormFields) throws(CodecError)
}

public struct FormFields: Sendable {
    public subscript(_ name: String) -> String? { get }
    public func all(_ name: String) -> [String]
}

public struct MultipartDecoder: Sendable {
    public var maxPartBytes: Int
    public var maxParts: Int
    public func decode(_ buffer: ByteBuffer, boundary: String) throws(CodecError) -> MultipartForm
}

public struct MultipartForm: Sendable {
    public var fields: FormFields
    public var files: [String: MultipartFile]
}

public struct MultipartFile: Sendable {
    public var filename: String?
    public var contentType: String?
    public var data: ByteBuffer
}
```

## Comportamento

1. Query: parse sem alocar `URL` do Foundation; percent-decoding UTF-8.
2. Form urlencoded: mesmo modelo de campos que query.
3. Multipart: exige `boundary`; rejeita acima de `maxParts` / `maxPartBytes`.
4. Campos repetidos: `all(name)`; decode tipado define se pega first ou array.

## Casos de borda e erros

| Caso | Comportamento |
|------|----------------|
| Percent-encoding inválido | `syntax` |
| Boundary ausente | 400 |
| Parte sem nome | Ignorada ou erro (documentar: erro) |
| Arquivo sem filename | Permitido; `filename == nil` |

## Impacto em performance

- Evitar `Data` intermediário; manter `ByteBuffer` nos files.
- Uploads grandes: documentar que v1 é in-memory até o teto.

## Plano de testes

- Query com listas e unicode.
- Form round-trip fields.
- Multipart com 1 file + fields; limites.

## Critérios de aceite

- [ ] Query + form + multipart cobertos.
- [ ] Limites configuráveis.
- [ ] Sem Foundation no core path.

## Perguntas em aberto

- API de streaming para disco na v1.1.
- Charset diferente de UTF-8.
