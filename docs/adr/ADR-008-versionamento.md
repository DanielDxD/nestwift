# ADR-008 — Versionamento semântico e política de breaking changes

Status: aceito

Data: 2026-12-02

## Contexto

Frameworks jovens quebram API com frequência. Contribuidores e early adopters precisam saber o que é estável, o que é experimental e como o semver se aplica antes do `1.0.0`.

## Decisão

- SemVer a partir do primeiro tag público.
- Enquanto `0.x`: breaking changes permitidos em `0.MINOR`; patches só para bugs/segurança sem quebrar API pública documentada nas specs.
- API pública = assinaturas nas specs `docs/specs/` e módulos exportados pelo umbrella `Nestwift` / packages estáveis.
- Mudança de API pública **exige** atualização da spec no mesmo PR.
- Prefixo experimental: tipos/módulos marcados `@_spi(Experimental)` ou pasta/docs “experimental” não seguem a mesma garantia.
- Release `0.1.0` = Fase 7 do roadmap (núcleo + DX mínima); `1.0.0` só com política de estabilidade anunciada e cobertura de testes/benchmarks acordada.

## Alternativas consideradas

### A. SemVer estrito já em `0.1`

- Prós: previsibilidade.
- Contras: paralisa iteração do núcleo.

### B. `0.x` flexível + specs como contrato (recomendado)

- Prós: itera rápido; specs ancoram o que é “público”.
- Contras: adopters `0.x` devem pináar versões.

### C. CalVer

- Prós: data visível.
- Contras: pouco usual no SPM; não comunica breaking.

## Consequências

- CHANGELOG obrigatório por release.
- Branch/PR por spec (`feat/spec-005-container`) alinhado à convenção do briefing.
- Depreciações: marcar na spec + warning de compile quando possível, remover no próximo minor `0.x` ou em `1.0` conforme anúncio.
