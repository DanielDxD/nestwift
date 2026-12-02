# ADR-003 — Estratégia de DI e escopos

Status: aceito

Data: 2026-12-02

## Contexto

O NestJS resolve DI em runtime com reflexão. Em Swift queremos falhar cedo (boot/build), hot path sem existenciais e testes com `overrideProvider`. As opções do briefing são: container dinâmico (A), grafo gerado/resolvido no boot (B), grafo 100% estático em compile time (C).

## Decisão

Adotar a **opção B**: descritores de provider registrados à mão na Fase 1; macros (`@Injectable`, `@Module`) geram os **mesmos** descritores na Fase 2.

Comportamento:

- Bootstrap valida ciclos, dependências faltando e regras `imports`/`exports`.
- Após `compile()`, o hot path lê referências já resolvidas (singletons) ou factories de escopo `request`.
- Sem `forwardRef` / ciclos: erro claro com o caminho do ciclo.
- Escopos v1: `singleton` (padrão) e `request` via contexto explícito — **sem** `@TaskLocal` no hot path.
- Ferramentas de teste no core: `ContainerBuilder.override`, `FakeResolver`, `GraphSnapshot`, `InteractionLog` (detalhados na SPEC-005); SPEC-015 apenas envelopa a ergonomia.

## Alternativas consideradas

### A. Container dinâmico (`ObjectIdentifier → Any`)

- Prós: simples de implementar.
- Contras: falha tarde; custo e existênciais no resolve; frágil para typed throws.

### B. Grafo no boot (recomendado)

- Prós: valida no boot; composição entre módulos viável; macros geram o código manual; override em testes natural.
- Contras: boot um pouco mais complexo; ainda há um passo de resolução.

### C. Grafo 100% estático em compile time

- Prós: máximo desempenho e erros no build.
- Contras: composição cross-module e overrides de teste ficam difíceis; adiar para evolução futura.

## Consequências

- API manual primeiro valida a forma; macros não inventam outro modelo.
- `ProviderToken` tipado por metatype; sem tokens string.
- Override ocorre **antes** de `compile()`; não há segundo sistema de mock.
- Evolução para opção C pode ser um ADR futuro sem quebrar descritores se o modelo B for estável.
