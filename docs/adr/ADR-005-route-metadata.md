# ADR-005 — Modelo de metadados de rota (`RouteMetadata`)

Status: aceito

Data: 2026-12-02

## Contexto

NestJS usa `Reflector` e metadata em runtime. Nestwift quer metadata tipada, mesclada e compilada por rota no startup (guards, interceptors, pipes, filters, roles), sem reflexão no hot path.

## Decisão

Introduzir `RouteMetadata` como struct imutável gerada no bootstrap (à mão na Fase 1; por macro na Fase 3):

- Identidade da rota: método HTTP, path compilado, nome opcional.
- Cadeia já mesclada: global → módulo → controller → handler.
- Extensões tipadas (ex.: roles) via keys estáticas (`RouteMetadataKey`), não `Any` livre no hot path.
- Leitura no handler/guard via valor já materializado em `ExecutionContext`, não via lookup dinâmico.

## Alternativas consideradas

### A. Reflector estilo Nest (`Any` + string keys)

- Prós: familiar para quem vem do Nest.
- Contras: reflexão/existenciais; erros tarde; conflita com performance.

### B. `RouteMetadata` tipado e compilado (recomendado)

- Prós: falha no boot; hot path lê struct; macros geram o mesmo shape.
- Contras: extensões custom exigem keys tipadas.

### C. Só genéricos por rota sem bag de metadata

- Prós: máximo de static dispatch.
- Contras: roles e features cross-cutting ficam rígidas demais no v1.

## Consequências

- SPEC-003 e SPEC-004 referenciam `RouteMetadata` e a ordem de merge.
- Plugins (Auth, OpenAPI) registram keys tipadas; não há `Reflector` público no v1.
- Testes podem inspecionar metadata após o compile do router.
