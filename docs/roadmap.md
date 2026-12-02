# Nestwift — Roadmap checável

Fonte de verdade do progresso. Specs em [`docs/specs/`](specs/); ADRs em [`docs/adr/`](adr/); visão geral em [`docs/specs/briefing.md`](specs/briefing.md).

Convenção: branch por spec (`feat/spec-005-container`). Mudança de API pública atualiza a spec no mesmo PR. Commits: `feat:`, `fix:`, `perf:`, `docs:`.

---

## Legenda de status

| Marca | Significado |
| ----- | ----------- |
| `[x]` | Feito |
| `[ ]` | Pendente |
| **Gate** | Decisão obrigatória antes de avançar de fase |

---

## Documentação inicial

- [x] Briefing de planejamento
- [x] Specs SPEC-001 … SPEC-020 escritas
- [x] ADRs ADR-001 … ADR-009 escritos e aceitos
- [x] Roadmap checável (`docs/roadmap.md`)
- [x] ADRs da fundação aceitos formalmente (ADR-001, ADR-002, ADR-009)
- [x] LICENSE MIT no repositório (Copyright © 2026 Daniel Lopes)
- [x] README em inglês (instalação, docs, contribuição, status OSS)
- [x] Fase 0 implementada (spike, CI, baselines, ADR-010)

---

## Fase 0 — Spike e fundação (~1 semana)

Objetivo: repo compilável, spike HTTP mínimo, baseline de performance, decisão de foco.

### Entregas

- [x] `Package.swift` com targets da árvore do briefing (`NestwiftCore`, `NestwiftHTTP`, `NestwiftRouter`, `NestwiftTransport`, umbrella, testes)
- [x] CI: build + testes em macOS e Linux (Swift 6.2, ADR-001)
- [x] Spike: servidor NIO + router radix + 1 rota JSON, **sem macros** (`SpikeHello`)
- [x] Baseline req/s e p99 vs Hummingbird e Vapor (mesmo hardware) — [SPEC-020](specs/SPEC-020-benchmarks.md)
- [x] Publicar baseline em [`docs/specs/baselines/phase-0.md`](specs/baselines/phase-0.md)
- [x] Zero warnings em Swift 6 strict concurrency no spike
- [x] `package-benchmark` do router em `Benchmarks/`

### ADRs desta fase

- [x] [ADR-001](adr/ADR-001-toolchain-plataformas.md) aceito
- [x] [ADR-002](adr/ADR-002-sem-foundation-no-core.md) aceito
- [x] [ADR-009](adr/ADR-009-nome-licenca-org.md) aceito (nome/licença/org)
- [x] [ADR-010](adr/ADR-010-gate-0-diferencial.md) Gate 0 aceito (**ambos**)

### Gate

- [x] **Gate 0:** diferencial = **performance + ergonomia** ([ADR-010](adr/ADR-010-gate-0-diferencial.md))

---

## Fase 1 — Núcleo sem macros

Objetivo: API manual aprovada; CRUD de exemplo à mão; benchmarks de regressão no CI.

### Specs

- [ ] [SPEC-001](specs/SPEC-001-transporte-http.md) — Transporte HTTP/1.1, lifecycle, graceful shutdown
- [ ] [SPEC-002](specs/SPEC-002-tipos-http-execution-context.md) — Tipos HTTP e `ExecutionContext`
- [ ] [SPEC-003](specs/SPEC-003-router.md) — Router radix, params, grupos, conflitos
- [ ] [SPEC-004](specs/SPEC-004-pipeline.md) — Guards, interceptors, pipes, filters
- [ ] [SPEC-005](specs/SPEC-005-container-di.md) — Container DI + ferramentas de mock (`override`, `FakeResolver`, `GraphSnapshot`, `InteractionLog`)

### ADRs de suporte

- [x] [ADR-003](adr/ADR-003-estrategia-di.md) aceito
- [x] [ADR-004](adr/ADR-004-typed-throws.md) aceito
- [x] [ADR-005](adr/ADR-005-route-metadata.md) aceito
- [x] [ADR-007](adr/ADR-007-unchecked-sendable.md) aceito

### Entregas

- [ ] Servidor HTTP/1.1 com graceful shutdown
- [ ] Router com params tipados, grupos e detecção de conflito no boot
- [ ] Pipeline compilado por rota (existênciais só no bootstrap)
- [ ] `Container` com registro manual, ordenação topológica, ciclos e faltas no boot
- [ ] Escopos `singleton` e `request` (sem `@TaskLocal` no hot path)
- [ ] Override / `FakeResolver` / `GraphSnapshot` testados no core
- [ ] Benchmarks de regressão em CI (falha além do limiar) — [SPEC-020](specs/SPEC-020-benchmarks.md)
- [ ] Exemplo CRUD completo **escrito à mão** (sem macros)

### Gate

- [ ] **Gate 1:** API manual do CRUD aprovada; macros só depois deste gate

---

## Fase 2 — Módulos e macros de DI

Objetivo: açúcar sobre o modelo manual da Fase 1; core continua sem depender de macros.

### Specs

- [ ] [SPEC-006](specs/SPEC-006-modulos.md) — Imports/exports, globais, `forRoot`, lifecycle hooks
- [ ] [SPEC-009](specs/SPEC-009-macros-injectable-module.md) — `@Injectable`, `@Module`

### Entregas

- [ ] `@Injectable` / `@Module` geram o código manual da Fase 1
- [ ] Validação `imports`/`exports` com erros claros
- [ ] Lifecycle: `OnModuleInit`, `OnApplicationBootstrap`, `OnModuleDestroy`, `OnApplicationShutdown`
- [ ] Testes de expansão de macro + diagnósticos/fix-its
- [ ] Medir impacto no tempo de compilação (50+ injectables sintéticos)

### Gate

- [ ] **Gate 2:** expansão equivalente ao manual; tempo de build dentro do limite acordado

---

## Fase 3 — Controllers e extração de parâmetros

### Specs

- [ ] [SPEC-010](specs/SPEC-010-macros-controller.md) — `@Controller`, verbos, params, UseGuards/…

### Entregas

- [ ] `@Controller`, `@Get` / `@Post` / `@Put` / `@Patch` / `@Delete`
- [ ] `@Param`, `@Query`, `@Body`, `@Headers`
- [ ] `@UseGuards`, `@UseInterceptors`, `@UsePipes`, `@UseFilters`
- [ ] `@Roles` e leitura via `RouteMetadata`
- [ ] 400 automático em parâmetro inválido

### Gate

- [ ] **Gate 3:** controller macro cobre o CRUD da Fase 1 sem registro manual de rotas

---

## Fase 4 — Codec, validação e erros

### Specs

- [ ] [SPEC-007](specs/SPEC-007-codec-json.md) — JSON zero-copy
- [ ] [SPEC-008](specs/SPEC-008-form-multipart-query.md) — Form / Multipart / Query
- [ ] [SPEC-011](specs/SPEC-011-validacao-dtos.md) — Validação e DTOs
- [ ] [SPEC-012](specs/SPEC-012-erros-problem-details.md) — Problem Details

### ADRs de suporte

- [x] [ADR-006](adr/ADR-006-json-macro-vs-codable.md) aceito

### Entregas

- [ ] JSON zero-copy vs `JSONDecoder` com benchmark
- [ ] Query / Form / Multipart com limites
- [ ] Validação declarativa (`Validatable` + macros)
- [ ] Problem Details por padrão (`application/problem+json`)

### Gate

- [ ] **Gate 4:** codec sem Foundation no hot path; 422/400 mapeados; benchmark de JSON documentado

---

## Fase 5 — Config, observabilidade e testes

### Specs

- [ ] [SPEC-013](specs/SPEC-013-config-tipada.md) — Config tipada
- [ ] [SPEC-014](specs/SPEC-014-observabilidade.md) — Logs, métricas, tracing, request-id
- [ ] [SPEC-015](specs/SPEC-015-testing-module.md) — Testing module (reexporta override do SPEC-005)

### Entregas

- [ ] `ConfigModule` tipado (`forRoot`) — confirmar maturidade de `swift-configuration`
- [ ] Logs / métricas / tracing + request-id
- [ ] `NestwiftTesting` com `overrideProvider` e `InMemoryHTTPClient`
- [ ] Documentar: unitário com `FakeResolver` vs integração com testing module

### Gate

- [ ] **Gate 5:** suíte de exemplo sobe módulo com mock de repositório e HTTP in-memory

---

## Fase 6 — Ecossistema

### Specs

- [ ] [SPEC-016](specs/SPEC-016-openapi.md) — OpenAPI
- [ ] [SPEC-017](specs/SPEC-017-auth.md) — Auth plugin
- [ ] [SPEC-018](specs/SPEC-018-websocket-sse.md) — WebSocket / SSE

### Entregas

- [ ] OpenAPI gerado dos mesmos metadados/macros
- [ ] Auth plugin (JWT, API keys, sessions)
- [ ] WebSocket / SSE
- [ ] HTTP/2 e TLS (ou documentar terminação no proxy — pergunta em aberto do briefing)
- [ ] Adapter de banco (PostgresNIO) + exemplo com DB real

### Gate

- [ ] **Gate 6:** plugin Auth + OpenAPI + exemplo com DB compilando fora do core

---

## Fase 7 — DX, docs e lançamento

### Specs

- [ ] [SPEC-019](specs/SPEC-019-cli.md) — CLI
- [ ] [SPEC-020](specs/SPEC-020-benchmarks.md) — metas finais / TechEmpower (contínuo desde Fase 0)

### ADRs de suporte

- [x] [ADR-008](adr/ADR-008-versionamento.md) aceito

### Entregas

- [ ] CLI: `new`, `generate module|controller|service`
- [ ] Documentação: getting started, conceitos, receitas, migração Vapor/Nest
- [ ] Templates e exemplos
- [ ] Benchmark público (com banco) e submissão ao TechEmpower
- [ ] Release `0.1.0` com política de versionamento

### Gate

- [ ] **Gate 7:** tag `0.1.0` publicada; docs mínimas e LICENSE ok

---

## Contínuo (todas as fases)

- [ ] Benchmarks em CI com limiar de regressão
- [ ] Revisar `Sendable` / isolamento a cada fase (ADR-007)
- [ ] Atualizar ADRs quando uma decisão mudar
- [ ] Core (`NestwiftCore`, `NestwiftHTTP`, `NestwiftRouter`) **sem** dependência de `NestwiftMacros`
- [ ] Sem `forwardRef` / ciclos (erro claro no boot)
- [ ] Perguntar antes de dependência fora da seção 4 do briefing

---

## Metas globais (placeholders até o baseline da Fase 0)

Valores a preencher após Gate 0:

- [ ] Throughput hello-world ≥ Hummingbird no mesmo hardware
- [ ] p99 ≤ baseline + X% (definir X)
- [ ] Teto de alocações por request no hot path (`package-benchmark`)
- [ ] Overhead do pipeline com N guards medido e documentado
- [ ] Tempo de build limpo com 50+ controllers sintéticos abaixo do limite
- [ ] Zero warnings em Swift 6 strict concurrency
- [ ] Cobertura de testes do core ≥ meta definida
- [ ] Todo erro de DI/macro acionável (o quê, onde, como corrigir)

---

## Não-objetivos do v1 (checagem de escopo)

Não implementar / não expandir sem novo ADR:

- [x] Sem ORM próprio (adapters finos apenas)
- [x] Sem `forwardRef` / ciclos
- [x] Sem módulos dinâmicos além de `forRoot` estático
- [x] Sem Windows no v1
- [x] Sem GraphQL, microservices transport e SSR no v1
- [x] Sem Foundation no core (ADR-002)

---

## Ordem sugerida de PRs (Fase 0 → 1)

1. `chore:` Package.swift + CI + LICENSE (quando ADR-009 fechar)
2. `feat/spec-001-transporte` — spike listen/shutdown
3. `feat/spec-003-router` — trie + match
4. `feat/spec-002-execution-context` — tipos compartilhados
5. `feat/spec-004-pipeline` — cadeia compilada
6. `feat/spec-005-container` — DI + mocks de teste
7. `perf:` baseline + limiar CI (SPEC-020)
8. `docs/examples:` CRUD manual → Gate 1

---

## Perguntas em aberto (bloqueiam só quando a fase exigir)

Ver também seção 15 do [briefing](specs/briefing.md).

- [x] Licença final: MIT — ADR-009
- [x] Open source desde o início (ADR-009)

- [ ] Deploy prioritário (Docker/Linux, Static Linux SDK)
- [ ] HTTP/2 e TLS no processo vs proxy — Fase 6
- [ ] Primeiro adapter de banco (PostgresNIO?) — Fase 6
- [ ] Meta: produtos internos vs comunidade
