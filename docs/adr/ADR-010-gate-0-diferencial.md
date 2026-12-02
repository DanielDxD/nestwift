# ADR-010 — Gate 0: diferencial do projeto (performance + ergonomia)

Status: aceito

Data: 2026-12-02

## Contexto

A Fase 0 exige um gate: decidir se Nestwift compete em **performance**, **ergonomia**, ou **ambos**, com base no spike HTTP e no baseline vs Hummingbird e Vapor ([SPEC-020](../specs/SPEC-020-benchmarks.md), [phase-0.md](../specs/baselines/phase-0.md)).

## Decisão

O diferencial do projeto é **ambos**:

1. **Ergonomia** estilo Nest (módulos, DI com override em testes, pipeline, macros depois da API manual) — eixo não negociável do briefing.
2. **Performance** como meta contínua e verificável (hot path sem existênciais, codec ByteBuffer, benchmarks em CI a partir da Fase 1).

O spike Phase 0 (`SpikeHello`, release, `oha -z 8s -c 50`, mediana de 2 runs neste host Darwin/arm64) mostrou Nestwift competitivo:

| Framework   | req/s (median) | p50 (ms) | p99 (ms) |
| ----------- | -------------: | -------: | -------: |
| nestwift    |         138466 |    0.171 |    3.553 |
| hummingbird |         120386 |    0.193 |    4.333 |
| vapor       |          61972 |    0.654 |    2.827 |

Números são de **uma máquina de desenvolvimento**; não são meta pública final. Servem para não abandonar o eixo de performance cedo.

## Alternativas consideradas

### A. Só ergonomia

- Prós: reduz pressão de micro-otimização.
- Contras: perde o posicionamento vs Hummingbird/Vapor; benchmarks do briefing ficariam decorativos.

### B. Só performance

- Prós: foco estreito.
- Contras: abandona a proposta Nest-like; conflita com specs de DI/macros/testing.

### C. Ambos (recomendado / aceito)

- Prós: alinhado ao briefing; baseline do spike não contradiz a hipótese.
- Contras: escopo maior; exige disciplina de gate por fase.

## Consequências

- Fases 1+ mantêm API manual primeiro e benchmarks de regressão (limiar após baseline estável).
- Se uma fase futura mostrar regressão estrutural vs Hummingbird no mesmo hardware de CI, abrir ADR substituto antes de cortar o eixo de performance.
- Documentação pública (README) declara os dois eixos; TechEmpower permanece Fase 7.
