# Nestwift — Briefing de Planejamento

> Framework backend em Swift, focado em performance, com ergonomia no estilo NestJS (módulos, DI, controllers, guards, pipes, interceptors, filters).
> Este documento é o ponto de partida para gerar specs, ADRs e o roadmap. Tudo marcado com `[ ]` é checável.

---

## 1. Visão

**Uma frase:** o Nest do ecossistema Swift, mais rápido e mais seguro que o Vapor, com o grafo de dependências verificado em compile time/boot e zero custo escondido no hot path.

**Problema que resolve**

- Vapor: API verbosa (`req.content.decode`, `req.parameters.get`), uso pesado de existenciais (`any Middleware`), DI em runtime e `Codable` baseado em reflexão.
- Falta no ecossistema Swift uma convenção arquitetural forte (módulos, camadas, testes com override de providers) como a do Nest.

**Público-alvo**

- Devs Swift que querem backend com arquitetura organizada (Clean Architecture / DDD / CQRS).
- Times vindos de NestJS/Spring/.NET que querem Swift no servidor.

**Diferenciais (hipóteses a validar com benchmark)**

1. Despacho estático e pipeline compilado por rota (sem existenciais no hot path).
2. DI com grafo validado no boot (e, futuramente, 100% estático).
3. JSON/Form sem reflexão, direto sobre `ByteBuffer`.
4. Macros que geram exatamente o código que se escreveria à mão.
5. Testing module com `overrideProvider`.
6. OpenAPI gerado dos mesmos macros, sem anotação duplicada.

## 2. Não-objetivos (v1)

- [ ] Não implementar ORM próprio (usar PostgresNIO/Fluent via adapters finos).
- [ ] Não replicar `forwardRef` / dependências circulares (proibido, erro claro no boot).
- [ ] Não suportar módulos dinâmicos complexos além de `forRoot(...)` estático.
- [ ] Não suportar Windows no v1 (Linux + macOS primeiro).
- [ ] Não implementar GraphQL, microservices transport e SSR no v1.
- [ ] Não depender de Foundation no core.

## 3. Princípios de design

1. **Sem custo escondido:** o que o macro gera deve ser legível e equivalente ao código manual.
2. **API manual primeiro, macros depois:** o core funciona sem macros.
3. **Falhar cedo:** erro de DI, rota duplicada ou parâmetro inválido aparece no build ou no boot, nunca em produção.
4. **Genéricos > existenciais** no hot path; existenciais só no bootstrap.
5. **Concorrência estrita:** Swift 6 language mode, tudo `Sendable`, sem `@unchecked Sendable` sem justificativa em ADR.
6. **Não imitar o Nest quando Swift tem forma melhor** (protocolos, tipos, typed throws).
7. **Benchmarks em CI** desde a fase 1.

## 4. Stack e dependências

| Camada                    | Escolha                                                   | Observação                       |
| ------------------------- | --------------------------------------------------------- | -------------------------------- |
| Transporte                | SwiftNIO (`NIOAsyncChannel`)                              | HTTP/1.1 primeiro, HTTP/2 depois |
| Tipos HTTP                | `swift-http-types`                                        |                                  |
| Lifecycle                 | `swift-service-lifecycle`                                 | graceful shutdown                |
| Logs / métricas / tracing | `swift-log`, `swift-metrics`, `swift-distributed-tracing` |                                  |
| Config                    | `swift-configuration`                                     | verificar maturidade da versão   |
| Macros                    | `swift-syntax`                                            | medir impacto no tempo de build  |
| Benchmarks                | `package-benchmark` (ordo-one) + `wrk`/`oha`              |                                  |
| Testes                    | Swift Testing                                             |                                  |
| Toolchain mínimo          | Swift 6.x (fixar no `Package.swift` e documentar)         |                                  |

- [ ] Definir toolchain mínimo e plataformas suportadas (ADR-001).
- [ ] Confirmar disponibilidade/estabilidade de `swift-configuration` e `Span`/`UTF8Span` no toolchain escolhido.

## 5. Arquitetura

```
┌───────────────────────────────────────────────────┐
│ Plugins: OpenAPI, Auth, Queue, WebSocket, Schedule│
├───────────────────────────────────────────────────┤
│ Macros: @Module @Injectable @Controller @Get ...  │
├───────────────────────────────────────────────────┤
│ Container (DI): grafo, escopos, lifecycle hooks   │
├───────────────────────────────────────────────────┤
│ Request pipeline: guards → interceptors → pipes   │
│                   → handler → filters             │
├───────────────────────────────────────────────────┤
│ Router (radix trie) + Codec (ByteBuffer)          │
├───────────────────────────────────────────────────┤
│ Transport: SwiftNIO + swift-http-types            │
└───────────────────────────────────────────────────┘
```

### 5.1 Mapeamento Nest → Nestwift

| NestJS                         | Nestwift                                                                    |
| ------------------------------ | --------------------------------------------------------------------------- |
| `@Module`                      | `@Module` + `protocol Module` (imports, providers, controllers, exports)    |
| `@Injectable`                  | `@Injectable` (gera init e descriptor de dependências)                      |
| `@Controller` / `@Get`...      | idem                                                                        |
| `@Body/@Param/@Query/@Headers` | parâmetros anotados, extraídos por macro                                    |
| Guards                         | `protocol Guard` + `@UseGuards`                                             |
| Pipes                          | `protocol Pipe` + `@Validate`                                               |
| Interceptors                   | `protocol Interceptor`                                                      |
| Exception Filters              | `protocol ExceptionFilter` + `HTTPError` tipado (Problem Details, RFC 9457) |
| `Reflector` / metadata         | `RouteMetadata` tipado gerado por macro                                     |
| `Test.createTestingModule`     | `NestwiftTesting` com `overrideProvider`                                    |
| `ConfigModule`                 | `ConfigModule` sobre `swift-configuration`                                  |

### 5.2 Ciclo de request

`Transport → Router → Middleware → Guards → Interceptors(before) → Pipes → Handler → Interceptors(after) → Serializer → Response`
Erros em qualquer etapa → `ExceptionFilter` mais específico (handler > controller > módulo > global).

- [ ] A cadeia (global + módulo + controller + handler) é **mesclada e compilada por rota no startup** em array imutável.
- [ ] Rotas sem guards/interceptors pulam o loop.

### 5.3 DI — decisão a registrar (ADR-003)

| Opção                                                                | Prós                                                           | Contras                                   |
| -------------------------------------------------------------------- | -------------------------------------------------------------- | ----------------------------------------- |
| A. Container dinâmico (`ObjectIdentifier → Any`)                     | Simples                                                        | Custo em runtime, falha tarde             |
| **B. Grafo gerado por macro, resolvido no boot** (recomendada p/ v1) | Valida ciclos/faltas no boot, hot path lê referência resolvida | Boot um pouco mais complexo               |
| C. Grafo 100% estático em compile time                               | Mais rápido                                                    | Erros e composição entre módulos difíceis |

- [ ] Escopos v1: `singleton` (padrão) e `request` (via contexto explícito, **sem** `@TaskLocal` no hot path).
- [ ] Ordenação topológica + detecção de ciclos com mensagem mostrando o caminho do ciclo.
- [ ] Regras de `exports`/`imports` validadas (provider não exportado não é visível).
- [ ] Hooks: `OnModuleInit`, `OnApplicationBootstrap`, `OnModuleDestroy`, `OnApplicationShutdown`.

### 5.4 Performance — orçamento de decisões

- [ ] Genéricos e pipeline concreto no hot path; existenciais só no bootstrap.
- [ ] Router: radix trie imutável, lookup sem alocação.
- [ ] Zero-copy sobre `ByteBuffer`; evitar `Data`/`String` intermediários.
- [ ] JSON sem reflexão (macro gera encode/decode), sem `JSONDecoder` do Foundation no hot path.
- [ ] Typed throws nos handlers.
- [ ] `RequestContext` pequeno (struct); reuso de buffers por conexão.
- [ ] Um `EventLoopGroup` por núcleo; minimizar hops entre executores.

### 5.5 Tratamento de erros

- [ ] `HTTPError` tipado com status, tipo, título, detalhe e extensões (Problem Details).
- [ ] Mapeamento padrão: falha de decode/validação → 400/422; não encontrado → 404; guard negou → 401/403.
- [ ] Erros de macro (compile time) com `Diagnostic` e fix-its.

## 6. Estrutura do repositório

```
Nestwift/
├── Package.swift
├── Sources/
│   ├── NestwiftCore/        # Module, Provider, Container, lifecycle
│   ├── NestwiftHTTP/        # Request/Response, ExecutionContext, pipeline
│   ├── NestwiftRouter/      # Radix trie, metadados de rota
│   ├── NestwiftTransport/   # SwiftNIO, HTTP/1.1, HTTP/2, TLS
│   ├── NestwiftCodec/       # JSON/Form/Multipart sobre ByteBuffer
│   ├── NestwiftMacros/      # Implementação (swift-syntax)
│   ├── Nestwift/            # Umbrella
│   ├── NestwiftConfig/
│   ├── NestwiftOpenAPI/
│   ├── NestwiftAuth/
│   ├── NestwiftTesting/
│   └── NestwiftCLI/
├── Tests/
├── Benchmarks/
├── Examples/
├── docs/
│   ├── adr/                 # decisões de arquitetura
│   └── specs/               # uma spec por feature
└── BRIEFING.md              # este arquivo
```

- [x] Core (`NestwiftCore`, `NestwiftHTTP`, `NestwiftRouter`) **não depende** de `NestwiftMacros`.

## 7. API alvo (referência para specs)

```swift
@Injectable
struct UserService {
    let repo: UserRepository

    func find(_ id: UUID) async throws(HTTPError) -> User {
        guard let user = try await repo.find(id) else { throw .notFound }
        return user
    }
}

@Controller("/users")
@UseGuards(AuthGuard.self)
struct UserController {
    let service: UserService

    @Get("/:id")
    func find(@Param id: UUID) async throws(HTTPError) -> User {
        try await service.find(id)
    }

    @Post
    @Roles(.admin)
    func create(@Body dto: CreateUserDTO) async throws -> Created<User> { ... }
}

@Module
struct UserModule: Module {
    var providers: [any Provider] { [UserService.self, UserRepository.self] }
    var controllers: [any Controller.Type] { [UserController.self] }
    var exports: [any Provider] { [UserService.self] }
}

@Module
struct AppModule: Module {
    var imports: [any Module] { [ConfigModule(), DatabaseModule(), UserModule()] }
}

@main
struct Main {
    static func main() async throws {
        let app = try await NestwiftFactory.create(AppModule())
        try await app.listen(port: 3000)
    }
}
```

> Esta é a **API desejada**. A fase 1 deve produzir o equivalente **escrito à mão, sem macros**, para validar a forma antes de gerar código.

## 8. Specs a escrever (`docs/specs/`)

Cada spec deve ter: contexto, objetivo, API pública (assinaturas), comportamento, casos de borda, erros, critérios de aceite, plano de testes, impacto em performance.

- [x] SPEC-001 Transporte e servidor HTTP (NIOAsyncChannel, lifecycle, graceful shutdown)
- [x] SPEC-002 Tipos HTTP e `ExecutionContext`
- [x] SPEC-003 Router (radix trie, params tipados, grupos, prefixos, conflitos de rota)
- [x] SPEC-004 Pipeline (guards, interceptors, pipes, filters) e ordem de execução
- [x] SPEC-005 Container de DI (registro, escopos, resolução, ciclos, exports)
- [x] SPEC-006 Módulos (imports/exports, visibilidade, módulos globais, `forRoot` estático)
- [x] SPEC-007 Codec JSON zero-copy (decode/encode, erros, limites de tamanho)
- [x] SPEC-008 Form / Multipart / Query
- [x] SPEC-009 Macros: `@Injectable`, `@Module`
- [x] SPEC-010 Macros: `@Controller`, verbos, `@Param/@Query/@Body/@Headers`
- [x] SPEC-011 Validação (`@Validate`, `@Range`, ...) e DTOs
- [x] SPEC-012 Erros e Problem Details
- [x] SPEC-013 Config tipada
- [x] SPEC-014 Observabilidade (logs, métricas, tracing, request-id)
- [x] SPEC-015 Testing module (`overrideProvider`, client in-memory)
- [x] SPEC-016 OpenAPI
- [x] SPEC-017 Auth (JWT, API keys, sessions) como plugin
- [x] SPEC-018 WebSocket / SSE
- [x] SPEC-019 CLI (`nest new`, `generate module|controller|service`)
- [x] SPEC-020 Estratégia de benchmark e metas de performance

## 9. ADRs iniciais (`docs/adr/`)

- [x] ADR-001 Toolchain mínimo, plataformas e Swift 6 strict concurrency
- [x] ADR-002 Sem Foundation no core
- [x] ADR-003 Estratégia de DI (A/B/C) e escopos
- [x] ADR-004 Typed throws vs `any Error` nos handlers
- [x] ADR-005 Modelo de metadados de rota (`RouteMetadata`)
- [x] ADR-006 Geração de JSON por macro vs `Codable`
- [x] ADR-007 Política de `@unchecked Sendable` e isolamento
- [x] ADR-008 Versionamento semântico e política de breaking changes
- [x] ADR-009 Nome, licença e organização do repositório

## 10. Roadmap checável

> **Fonte de verdade:** [`docs/roadmap.md`](../roadmap.md) (fases 0–7, gates, contínuo, metas, ordem de PRs).
> Resumo abaixo; marcar progresso no arquivo do roadmap.

### Fase 0 — Spike e fundação (1 semana)

- [x] Repo, `Package.swift`, CI (build + testes Linux/macOS)
- [x] Spike: servidor NIO + router radix + 1 rota JSON, sem macros
- [x] Baseline de req/s e p99 vs Hummingbird e Vapor, mesmo hardware
- [x] **Gate:** diferencial = performance + ergonomia ([ADR-010](../adr/ADR-010-gate-0-diferencial.md))
- [x] ADR-001, ADR-002, ADR-009 aceitos

### Fase 1 — Núcleo sem macros

- [ ] SPEC-001, 002, 003, 004, 005 implementadas
- [ ] Servidor HTTP/1.1 com graceful shutdown
- [ ] Router com params tipados, grupos e detecção de conflito
- [ ] Pipeline compilado por rota (guards/interceptors/pipes/filters)
- [ ] `Container` com registro manual e resolução topológica
- [ ] Detecção de ciclos e dependência faltando no boot
- [ ] Ferramentas de mock do DI (`override`, `FakeResolver`, `GraphSnapshot`)
- [ ] Benchmarks de regressão em CI (falha se piorar além do limiar)
- [ ] **Gate:** exemplo CRUD completo escrito à mão e API aprovada

### Fase 2 — Módulos e macros de DI

- [ ] SPEC-006, 009 implementadas
- [ ] `@Injectable`, `@Module` gerando o código manual da fase 1
- [ ] Validação `imports`/`exports` com erros claros
- [ ] Lifecycle hooks
- [ ] Testes de macro (expansão esperada) + diagnósticos
- [ ] Medir impacto no tempo de compilação

### Fase 3 — Controllers e extração de parâmetros

- [ ] SPEC-010 implementada
- [ ] `@Controller`, `@Get/@Post/@Put/@Patch/@Delete`
- [ ] `@Param`, `@Query`, `@Body`, `@Headers`
- [ ] `@UseGuards`, `@UseInterceptors`, `@UsePipes`, `@UseFilters`
- [ ] `@Roles` e leitura via `RouteMetadata`
- [ ] 400 automático em parâmetro inválido

### Fase 4 — Codec, validação e erros

- [ ] SPEC-007, 008, 011, 012 implementadas
- [ ] JSON zero-copy vs `JSONDecoder` com benchmark
- [ ] Query/Form/Multipart
- [ ] Validação declarativa
- [ ] Problem Details por padrão

### Fase 5 — Config, observabilidade e testes

- [ ] SPEC-013, 014, 015 implementadas
- [ ] `ConfigModule` tipado
- [ ] Logs/métricas/tracing + request-id
- [ ] `NestwiftTesting` com `overrideProvider` e client in-memory

### Fase 6 — Ecossistema

- [ ] SPEC-016, 017, 018 implementadas
- [ ] OpenAPI gerado
- [ ] Auth plugin (JWT, API keys)
- [ ] WebSocket/SSE, HTTP/2 e TLS
- [ ] Adapter de banco (PostgresNIO) e exemplo com DB real

### Fase 7 — DX, docs e lançamento

- [ ] SPEC-019 implementada
- [ ] CLI com `generate`
- [ ] Documentação (getting started, conceitos, receitas, migração do Vapor/Nest)
- [ ] Templates e exemplos
- [ ] Benchmark público (incluindo banco real) e submissão ao TechEmpower
- [ ] Release `0.1.0` com política de versionamento

### Contínuo

- [ ] Benchmarks em CI com limiar de regressão
- [ ] Revisar `Sendable`/isolamento a cada fase
- [ ] Atualizar ADRs quando uma decisão mudar

## 11. Metas e critérios de aceite globais

> Valores abaixo são **placeholders**: definir com o baseline da Fase 0.

- [ ] Throughput "hello world" ≥ Hummingbird no mesmo hardware (meta mínima)
- [ ] p99 de latência ≤ baseline + X%
- [ ] Alocações por request no hot path: medir e fixar teto (`package-benchmark`)
- [ ] Overhead do pipeline com N guards: medido e documentado
- [ ] Tempo de build limpo com 50+ controllers sintéticos: abaixo de limite definido
- [ ] Zero warnings em Swift 6 strict concurrency
- [ ] Cobertura de testes do core ≥ meta definida
- [ ] Todo erro de DI/macro acionável (diz o que, onde e como corrigir)

## 12. Riscos

| Risco                                 | Impacto | Mitigação                                                         |
| ------------------------------------- | ------- | ----------------------------------------------------------------- |
| Tempo de compilação com macros        | Alto    | Medir cedo; usar prebuilts de swift-syntax; manter macros simples |
| Mensagens de erro ruins dos macros    | Alto    | Investir em `Diagnostic`/fix-its desde a Fase 2                   |
| Ganho de performance não aparecer     | Médio   | Gate da Fase 0; focar em ergonomia se necessário                  |
| Ecossistema vazio (ORM, auth, mailer) | Alto    | Adapters finos sobre libs existentes                              |
| Evolução rápida do Swift 6.x          | Médio   | Fixar toolchain, documentar, CI em versões alvo                   |
| Escopo grande para dev solo           | Alto    | Core sem macros primeiro; plugins depois; cortar v1 sem dó        |
| Over-engineering imitando o Nest      | Médio   | Princípio 6; revisar cada feature contra o custo                  |

## 13. Convenções de trabalho

- Branch por spec: `feat/spec-005-container`.
- Toda mudança de API pública exige atualização da spec correspondente.
- PR só passa com testes + benchmark sem regressão.
- Commits em convenção (`feat:`, `fix:`, `perf:`, `docs:`).
- Nomes de módulos com prefixo `Nestwift`; umbrella é `Nestwift`.

## 14. Instruções para o agente de planejamento (Cursor / Claude Code)

Ao receber este briefing:

1. Criar `docs/adr/` e `docs/specs/` com os arquivos listados nas seções 8 e 9, cada um com o template abaixo.
2. Começar pela **Fase 0** e pela **SPEC-001/003/004/005**; não gerar macros antes da Fase 1 estar aprovada.
3. Para cada spec, propor assinaturas Swift reais (protocolos e structs) e os casos de teste.
4. Marcar os checkboxes deste arquivo conforme as entregas forem concluídas.
5. Perguntar antes de adicionar dependência fora da seção 4.

**Template de spec**

```md
# SPEC-XXX — Título

## Contexto

## Objetivo / Não-objetivos

## API pública (assinaturas)

## Comportamento

## Casos de borda e erros

## Impacto em performance

## Plano de testes

## Critérios de aceite

## Perguntas em aberto
```

**Template de ADR**

```md
# ADR-XXX — Título

Status: proposto | aceito | substituído

## Contexto

## Decisão

## Alternativas consideradas

## Consequências
```

## 15. Perguntas em aberto

- [x] Nome final (Nestwift é provisório?) e licença (MIT/Apache-2.0)? — nome de trabalho Nestwift; licença MIT (Daniel Lopes)
- [x] Open source desde o início ou depois do MVP? — desde o início (ADR-009)
- [ ] Plataformas de deploy prioritárias (Docker/Linux, Static Linux SDK)?
- [ ] HTTP/2 e TLS no v1 ou terminação em proxy reverso?
- [ ] Qual banco/adapter será o primeiro (PostgresNIO)?
- [ ] Meta: uso interno nos produtos próprios ou adoção pela comunidade?
