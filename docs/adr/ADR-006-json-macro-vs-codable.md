# ADR-006 — Geração de JSON por macro vs `Codable`

Status: aceito

Data: 2026-12-02

## Contexto

`Codable` + `JSONDecoder` do Foundation usa reflexão e aloca intermediários. O briefing exige JSON zero-copy sobre `ByteBuffer` e macros que geram o código que se escreveria à mão. A Fase 1 ainda não tem macros; o codec precisa de um caminho manual primeiro.

## Decisão

- Fase 1–4: protocolo de codec manual (`HTTPBodyDecoder` / `HTTPBodyEncoder`) sobre `ByteBuffer`, sem `JSONDecoder` no hot path.
- Fase 4+: macro (ou gerador) produz encode/decode explícito equivalente ao código manual; `Codable` **não** é o contrato do hot path.
- Adapters opcionais podem expor ponte `Codable` para migração, fora do core path e fora das metas de benchmark.

## Alternativas consideradas

### A. `Codable` + Foundation no hot path

- Prós: zero código gerado; ecossistema amplo.
- Contras: reflexão, Foundation no core (viola ADR-002), perda de diferencial.

### B. Codec manual + macro depois (recomendado)

- Prós: valida API; benchmarks honestos; macro não inventa abstração nova.
- Contras: custo inicial de implementação; DTOs manuais até a macro.

### C. Dependência externa de JSON high-perf como único caminho

- Prós: menos código próprio.
- Contras: acoplamento; ainda precisa de integração ByteBuffer e erros Problem Details.

## Consequências

- SPEC-007 define limites de tamanho, erros de decode → 400/422 e critérios de benchmark vs `JSONDecoder`.
- OpenAPI (SPEC-016) deve reutilizar os mesmos descritores de DTO da macro, sem anotação duplicada.
