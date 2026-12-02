# ADR-009 — Nome, licença e organização do repositório

Status: aceito

Data: 2026-12-02

## Contexto

O briefing lista perguntas em aberto: nome final (Nestwift é provisório?), licença (MIT/Apache-2.0), open source desde o início, e organização do repositório. Isso afeta headers, Package.swift, CLA e branding das specs.

## Decisão

- **Nome:** Nestwift permanece como nome de trabalho; módulos com prefixo `Nestwift`; umbrella `Nestwift`. Renomeação só com ADR substituto.
- **Licença:** MIT — `LICENSE` no repositório, Copyright © 2026 Daniel Lopes.
- **Open source:** desde o início (repositório público assim que houver Fase 0 mínima: Package + CI + spike).
- **Organização:** monorepo SPM único conforme árvore da seção 6 do briefing; `docs/adr` + `docs/specs` versionados junto do código.

Perguntas da seção 15 que **permanecem abertas** e não bloqueiam as specs:

- Plataformas de deploy prioritárias (Docker/Linux, Static Linux SDK).
- Meta de adoção (produtos internos vs comunidade) — não altera o contrato técnico das specs.

## Alternativas consideradas

### A. Nome definitivo agora + Apache-2.0

- Prós: patente grant; nome estável.
- Contras: renomear cedo ainda é barato; Apache exige NOTICE mais cerimonial.

### B. Nome provisório + MIT + OSS imediato (recomendado)

- Prós: fricção baixa; alinhado a grande parte do ecossistema Swift.
- Contras: possível rename depois; MIT sem patent grant explícito.

### C. Closed source até MVP

- Prós: controle de narrativa.
- Contras: atrasa feedback; conflita com a decisão acima de OSS cedo.

## Consequências

- Não renomear packages nas specs até ADR substituto.
- `LICENSE` MIT com atribuição a Daniel Lopes já está na raiz do repositório.
- Trademark/nome conflitante: validar disponibilidade antes do `0.1.0`.
