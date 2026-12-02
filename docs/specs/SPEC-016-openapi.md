# SPEC-016 — OpenAPI

Fase: 6  
Módulo: `NestwiftOpenAPI`  
Dependências: SPEC-010, SPEC-011, ADR-006

## Contexto

OpenAPI gerado a partir dos mesmos macros/metadados de rotas e DTOs, sem anotação duplicada. Plugin opcional; core não depende dele.

## Objetivo / Não-objetivos

**Objetivo**

- Emitir OpenAPI 3.1 a partir de `RouteMetadata` + schemas de DTO.
- Endpoint opcional `/openapi.json` e UI estática mínima (ou link).
- Reutilizar constraints de validação quando existirem.

**Não-objetivos**

- Codegen de client.
- Overlay manual completo estilo Swagger annotations Nest (só escapes pontuais se inevitável).

## API pública (assinaturas)

```swift
public struct OpenAPIModule: Module {
    public static func forRoot(_ config: OpenAPIConfiguration) -> OpenAPIModule
}

public struct OpenAPIConfiguration: Sendable {
    public var title: String
    public var version: String
    public var path: String // default "/openapi.json"
}

public struct OpenAPIDocumentBuilder: Sendable {
    public func build(routes: [RouteMetadata], schemas: [SchemaDescriptor]) throws -> OpenAPIDocument
}

public struct SchemaDescriptor: Sendable {
    public var name: String
    public var jsonSchema: JSONSchemaNode
}
```

## Comportamento

1. No boot, coleta rotas compiladas e schemas exportados pelos DTOs (macro ou registro manual).
2. Gera document imutável; serve como GET estático.
3. Security schemes registrados pelo plugin Auth (SPEC-017) quando presente.

## Casos de borda e erros

| Caso | Comportamento |
|------|----------------|
| DTO sem schema | Omite body schema; warning no boot |
| Path param tipado | schema string/uuid/integer conforme conversor |
| Rotas duplicadas na doc | Não ocorre se router compile ok |

## Impacto em performance

- Geração só no boot; serve bytes já serializados.

## Plano de testes

- Snapshot do JSON OpenAPI de um CRUD mínimo.
- Path params e body ref.
- Config path customizado.

## Critérios de aceite

- [ ] Document 3.1 válido (validar com tooling).
- [ ] Sem anotações duplicadas no happy path.
- [ ] Plugin isolado do core.

## Perguntas em aberto

- Incluir Scalar/Swagger UI embutido ou só JSON no v1.
- Versão OpenAPI 3.0 vs 3.1.
