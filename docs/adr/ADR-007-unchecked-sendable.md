# ADR-007 — Política de `@unchecked Sendable` e isolamento

Status: aceito

Data: 2026-12-02

## Contexto

Swift 6 strict concurrency (ADR-001) proíbe “silenciar” avisos sem critério. NIO e caches podem forçar tipos que o compilador não prova como `Sendable`. Sem política, o core acumula `@unchecked Sendable` opaco.

## Decisão

- Proibido `@unchecked Sendable` no código público e no hot path sem ADR ou comentário `// SAFETY:` apontando invariante e issue/ADR.
- Preferir: structs imutáveis, actors (`InteractionLog`), isolamento de executor explícito, APIs que recebem `sending` / ownership quando aplicável.
- Wrappers NIO: isolar em `NestwiftTransport`; não vazar `@unchecked` para `NestwiftCore`/`NestwiftHTTP` sem revisão.
- Testes podem usar doubles `Sendable` escritos à mão; mocks não usam `@unchecked` para “facilitar”.

## Alternativas consideradas

### A. Banimento total absoluto

- Prós: disciplina máxima.
- Contras: pode bloquear integração NIO legítima.

### B. Política documentada + review (recomendado)

- Prós: pragmático; rastreável; alinhado ao briefing.
- Contras: exige disciplina em PR.

### C. Liberado em transport/codec

- Prós: velocidade de entrega.
- Contras: contágio para o core; benchmarks e races escondidos.

## Consequências

- CI com zero warnings; grep de `@unchecked Sendable` na revisão de PR.
- Cada uso justifica invariante (ex.: “imutável após boot”, “confinado ao EventLoop X”).
- Revisar a política a cada fase do roadmap (item contínuo do briefing).
