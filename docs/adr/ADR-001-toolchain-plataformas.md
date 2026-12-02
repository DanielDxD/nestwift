# ADR-001 — Toolchain mínimo, plataformas e Swift 6 strict concurrency

Status: aceito

Data: 2026-12-02

## Contexto

Nestwift precisa de um toolchain fixo para CI, benchmarks e macros (`swift-syntax`). O briefing exige Swift 6 language mode, tudo `Sendable`, e suporte a Linux + macOS no v1 (sem Windows). Dependências como `swift-configuration` e APIs de span precisam ser confirmadas no toolchain escolhido.

## Decisão

Adotar **Swift 6.2** (language mode Swift 6) como toolchain mínimo documentado no `Package.swift`.

Plataformas suportadas no v1:

- macOS 14+
- Linux: Ubuntu 22.04 e Amazon Linux 2 (CI e Docker)

Plataformas fora do v1: Windows, iOS/tvOS/watchOS como host de servidor, Static Linux SDK (avaliar depois do MVP).

Concorrência: modo estrito do Swift 6; zero warnings; `@unchecked Sendable` só com justificativa em ADR-007.

## Alternativas consideradas

### A. Swift 5.10 / 6.0 mínimo

- Prós: base instalada maior.
- Contras: perde melhorias recentes de concurrency e APIs; macros e `swift-syntax` ficam atrás do ecossistema NIO atual.

### B. Swift 6.2 (recomendado)

- Prós: alinhado ao ecossistema SwiftNIO/HTTP Types; strict concurrency maduro; base estável para CI dual (macOS + Linux).
- Contras: exige atualização consciente do toolchain nos contribuidores.

### C. Nightly / tip-of-tree

- Prós: APIs experimentais cedo.
- Contras: CI frágil; macros e dependências quebram com frequência.

## Consequências

- Documentar a versão exata no README e no `Package.swift` (`swift-tools-version`).
- CI deve falhar com warnings de concurrency.
- Confirmar maturidade de `swift-configuration` e disponibilidade de `Span`/`UTF8Span` antes da Fase 4/5; se ausente, adiar ou adaptar a SPEC correspondente.
- Pergunta em aberto da seção 15 (Static Linux SDK / deploy) permanece fora desta decisão até o MVP.
