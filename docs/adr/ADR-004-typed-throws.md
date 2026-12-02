# ADR-004 — Typed throws vs `any Error` nos handlers

Status: aceito

Data: 2026-12-02

## Contexto

Swift 6 oferece typed throws. Handlers HTTP precisam mapear falhas para Problem Details (`HTTPError`) de forma previsível. Existenciais (`any Error`) na fronteira do transporte são inevitáveis (NIO, libs externas), mas o pipeline interno pode ser mais preciso.

## Decisão

- Handlers de aplicação e serviços de domínio expõem `async throws(HTTPError)` quando o contrato for HTTP.
- Guards, pipes e filters tipados preferem `HTTPError` ou erros de domínio convertíveis.
- Fronteiras de transporte e middleware NIO usam `any Error`; o exception filter mais específico converte para `HTTPError` / Problem Details.
- Macros (Fase 3+) geram assinaturas com typed throws de `HTTPError` por padrão.

## Alternativas consideradas

### A. Tudo `throws` / `any Error`

- Prós: compatível com todo o ecossistema.
- Contras: perde estreitar o contrato; filters precisam de casting constante.

### B. Typed throws de `HTTPError` nos handlers (recomendado)

- Prós: alinhado ao princípio “Swift tem forma melhor”; mapeamento de status claro; melhor DX.
- Contras: libs de domínio que lançam outros erros exigem bridge explícita.

### C. Typed throws genérico por handler (`throws(E)`)

- Prós: flexível.
- Contras: complica o pipeline compilado por rota e a unificação de filters.

## Consequências

- SPEC-012 define `HTTPError` e o mapeamento padrão (400/401/403/404/422).
- Bridges de domínio → `HTTPError` ficam no módulo da feature, não no core genérico.
- Benchmarks não devem alocar wrappers extras só para tipagem de erro no happy path.
