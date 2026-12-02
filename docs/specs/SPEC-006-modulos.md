# SPEC-006 — Módulos (imports/exports, visibilidade, globais, `forRoot`)

Fase: 2  
Módulo: `NestwiftCore`  
Dependências: SPEC-005, ADR-003

## Contexto

Módulos organizam providers e controllers como no Nest, com `imports` / `exports` e visibilidade validada no boot. Sem módulos dinâmicos complexos além de `forRoot(...)` estático; sem `forwardRef`.

## Objetivo / Não-objetivos

**Objetivo**

- Protocolo `Module` manual (macros na SPEC-009).
- Visibilidade: provider só é injetável fora do módulo se exportado.
- Módulos globais e `forRoot` estático.
- Lifecycle hooks: `OnModuleInit`, `OnApplicationBootstrap`, `OnModuleDestroy`, `OnApplicationShutdown`.

**Não-objetivos**

- Módulos dinâmicos runtime / lazy modules complexos.
- Dependências circulares entre módulos.
- Implementar macros nesta spec.

## API pública (assinaturas)

```swift
public protocol Module: Sendable {
    var imports: [any Module] { get }
    var providers: [ProviderDescriptor] { get }
    var controllers: [any ControllerRegistration] { get }
    var exports: [AnyProviderToken] { get }
    var isGlobal: Bool { get }
}

public extension Module {
    var imports: [any Module] { [] }
    var providers: [ProviderDescriptor] { [] }
    var controllers: [any ControllerRegistration] { [] }
    var exports: [AnyProviderToken] { [] }
    var isGlobal: Bool { false }
}

public protocol OnModuleInit: Sendable {
    func onModuleInit() async throws
}
public protocol OnApplicationBootstrap: Sendable {
    func onApplicationBootstrap() async throws
}
public protocol OnModuleDestroy: Sendable {
    func onModuleDestroy() async throws
}
public protocol OnApplicationShutdown: Sendable {
    func onApplicationShutdown() async throws
}

public enum ConfigurableModule {
    public static func forRoot<Config: Sendable>(
        _ moduleType: (some Module).Type,
        config: Config
    ) -> any Module
}
```

## Comportamento

1. Bootstrap achata imports (DFS), detecta ciclo de módulos.
2. Providers de módulo global ficam visíveis para todos após import do global uma vez.
3. Provider não exportado: invisível para módulos importadores → `notExported`.
4. `forRoot` devolve módulo já configurado (valor estático); sem reconfig runtime.
5. Hooks: init por módulo na ordem topológica; bootstrap após todo init; destroy/shutdown em ordem inversa no graceful stop.

## Casos de borda e erros

| Caso | Comportamento |
|------|----------------|
| Import circular de módulos | Erro de boot com path |
| Export de token não provido | Erro de boot |
| Dois módulos proveem o mesmo token | `duplicate` ou política last-wins **proibida** — erro |
| Global importado duas vezes | Idempotente |

## Impacto em performance

- Só no boot; zero custo no hot path além do grafo já compilado (SPEC-005).

## Plano de testes

- Export/import feliz; não exportado falha.
- Global visível.
- Ciclo de módulos.
- Ordem dos lifecycle hooks.
- `forRoot` injeta config tipada.

## Critérios de aceite

- [ ] Protocolo Module + defaults.
- [ ] Validação exports/imports.
- [ ] Hooks cobertos por teste.
- [ ] Sem forwardRef.

## Perguntas em aberto

- Controllers exportáveis? (v1: não; só providers).
- Sintaxe final de `forRoot` vs struct `ConfigModule.Root`.
