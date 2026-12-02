# ADR-002 — Sem Foundation no core

Status: aceito

Data: 2026-12-02

## Contexto

Foundation no Linux ainda carrega custo e superfície amplos (`Data`, `JSONDecoder`, `URL`, etc.). O briefing mira hot path zero-copy sobre `ByteBuffer`, JSON sem reflexão e ausência de custo escondido. Misturar Foundation no core dificulta benchmarks honestos e acopla o framework a APIs que queremos substituir.

## Decisão

Os módulos `NestwiftCore`, `NestwiftHTTP`, `NestwiftRouter` e `NestwiftCodec` **não importam Foundation**.

Tipos de borda:

- Preferir `ByteBuffer`, `HTTPRequest`/`HTTPResponse` (`swift-http-types`), `Substring.UTF8View` / spans quando disponíveis.
- `String` e `Data` só em adapters explícitos (ex.: ponte para libs de terceiros ou exemplos), nunca no hot path do router/pipeline/codec.

Plugins e umbrella podem usar Foundation quando a dependência externa exigir (ex.: JWT), isolados em `NestwiftAuth` e similares.

## Alternativas consideradas

### A. Foundation livre no core

- Prós: DX familiar; `Codable` pronto.
- Contras: reflexão, alocações, dificulta “sem custo escondido”; conflita com SPEC-007.

### B. Sem Foundation no core (recomendado)

- Prós: hot path previsível; Linux mais leve; força API alinhada a NIO.
- Contras: mais código próprio no codec; curva de aprendizado.

### C. Foundation só em macOS

- Prós: aproveita Darwin.
- Contras: bifurcação de plataforma; CI e exemplos divergem.

## Consequências

- Testes do core não podem depender de `JSONDecoder`/`JSONEncoder` do Foundation no caminho sob teste.
- Exemplos e `NestwiftTesting` podem usar Foundation nas bordas se necessário, documentado.
- Qualquer violação (import Foundation no core) é regressão de arquitetura.
