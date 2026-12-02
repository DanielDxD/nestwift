# SPEC-010 — Macros: `@Controller`, verbos, parâmetros

Fase: 3  
Módulo: `NestwiftMacros`  
Dependências: SPEC-003, SPEC-004, SPEC-009, ADR-005  
Pré-requisito: Fase 1 aprovada; SPEC-009 estável

## Contexto

Macros HTTP geram registro de rotas, extração de `@Param` / `@Query` / `@Body` / `@Headers`, e anexos `@UseGuards` / `@UseInterceptors` / `@UsePipes` / `@UseFilters` / `@Roles` em `RouteMetadata`.

## Objetivo / Não-objetivos

**Objetivo**

- `@Controller`, `@Get/@Post/@Put/@Patch/@Delete`.
- Extração tipada de parâmetros; 400 automático se conversão falhar.
- Merge de guards/etc. na metadata.

**Não-objetivos**

- OpenAPI (SPEC-016) — reutilizará os mesmos metadados depois.
- Validação declarativa completa (SPEC-011); aqui só decode/conversão.

## API pública (assinaturas)

```swift
@attached(extension, conformances: ControllerRegistration, names: arbitrary)
public macro Controller(_ prefix: String = "") = #externalMacro(...)

@attached(peer)
public macro Get(_ path: String = "") = #externalMacro(...)
public macro Post(_ path: String = "") = #externalMacro(...)
public macro Put(_ path: String = "") = #externalMacro(...)
public macro Patch(_ path: String = "") = #externalMacro(...)
public macro Delete(_ path: String = "") = #externalMacro(...)

public macro Param(_ name: String? = nil) = #externalMacro(...)
public macro Query(_ name: String? = nil) = #externalMacro(...)
public macro Body() = #externalMacro(...)
public macro Headers(_ name: String? = nil) = #externalMacro(...)

public macro UseGuards(_ guards: any Guard.Type...) = #externalMacro(...)
public macro UseInterceptors(_ interceptors: any Interceptor.Type...) = #externalMacro(...)
public macro UsePipes(_ pipes: any Pipe.Type...) = #externalMacro(...)
public macro UseFilters(_ filters: any ExceptionFilter.Type...) = #externalMacro(...)
public macro Roles(_ roles: Role...) = #externalMacro(...)
```

## Comportamento

1. Prefixo do controller + path do método → `RoutePath`.
2. Parâmetros anotados viram pipes de extração antes do handler.
3. Param inválido (UUID malformado) → 400 sem entrar no handler.
4. `@Roles` grava extension tipada em `RouteMetadata` (ADR-005).
5. Código gerado registra no `RouterBuilder` o mesmo shape manual.

## Casos de borda e erros

| Caso | Comportamento |
|------|----------------|
| Dois `@Body` | Diagnostic |
| Path param nome diverge do `@Param` | Diagnostic ou bind explícito por nome |
| Método sem verbo | Não vira rota |
| Conflito de rota após expansão | Erro no boot do router |

## Impacto em performance

- Extração no hot path: zero reflexão; só código gerado.
- Medir build com 50+ controllers sintéticos.

## Plano de testes

- Expansão de controller com GET + Param.
- 400 em param inválido (teste de integração Fase 3).
- Roles legíveis via metadata.
- Snapshot de expansão.

## Critérios de aceite

- [ ] Verbos e parâmetros cobertos.
- [ ] UseGuards/Interceptors/Pipes/Filters mesclados.
- [ ] Equivalência com registro manual.
- [ ] Diagnósticos para anotações inválidas.

## Perguntas em aberto

- Retorno `Created<T>` e status codes via tipo de retorno vs annotation.
- Async throws(HTTPError) enforced pelo macro.
