# SPEC-009 — Macros: `@Injectable`, `@Module`

Fase: 2  
Módulo: `NestwiftMacros`  
Dependências: SPEC-005, SPEC-006, ADR-003  
Pré-requisito: Fase 1 aprovada (API manual estável)

## Contexto

Macros geram exatamente o código manual da Fase 1: descritores de provider, `make(resolver:)`, listas de `Module`. Core **não** depende de macros.

## Objetivo / Não-objetivos

**Objetivo**

- `@Injectable` gera init memberwise + descriptor + dependencies.
- `@Module` (ou extensão) gera/valida `providers` / `imports` / `exports`.
- Diagnósticos e fix-its acionáveis.
- Testes de expansão esperada.

**Não-objetivos**

- Macros de controller/HTTP (SPEC-010).
- Dependências circulares / forwardRef.
- Alterar o modelo de DI (só açúcar sobre SPEC-005).

## API pública (assinaturas)

```swift
@attached(member, names: named(make), named(dependencies), arbitrary)
@attached(extension, conformances: InjectableMarker, names: arbitrary)
public macro Injectable(scope: ProviderScope = .singleton) = #externalMacro(...)

@attached(extension, conformances: Module, names: arbitrary)
public macro Module() = #externalMacro(...)

public protocol InjectableMarker: Sendable {
    static var providerDescriptor: ProviderDescriptor { get }
}
```

Exemplo expandido esperado (conceitual):

```swift
@Injectable
struct UserService {
    let repo: any UserRepository
}
// → dependencies, make(resolver:), providerDescriptor com scope singleton
```

## Comportamento

1. Propriedades armazenadas viram dependências resolvidas por `ProviderToken` do tipo da propriedade.
2. Escopo via argumento do macro.
3. `@Module` em struct que declara `providers` como tipos: converte para descritores.
4. Erro se propriedade não for resolvível (tipo não Sendable / não registrado) — diagnóstico no build quando possível; restante no boot.

## Casos de borda e erros

| Caso | Comportamento |
|------|----------------|
| Propriedade `lazy` / computed | Diagnostic: só stored deps |
| Tipo existencial `any P` | Token `(any P).self` |
| Ciclo só detectável no boot | Mensagem com path (SPEC-005) |
| Uso sem import do macro target | Erro de compile normal |

## Impacto em performance

- Medir tempo de build com 50+ injectables sintéticos (SPEC-020).
- Prefira macros simples; prebuilt swift-syntax no CI.

## Plano de testes

- Snapshot da expansão (Swift Testing + MacroTesting se adotado).
- Diagnósticos para stored props inválidas.
- Módulo gerado passa no `ContainerBuilder.compile()`.

## Critérios de aceite

- [ ] Expansão equivalente ao manual da Fase 1.
- [ ] Core compila sem linkar macros.
- [ ] Diagnósticos com fix-its básicos.
- [ ] Medição de build documentada.

## Perguntas em aberto

- Biblioteca de teste de macros padrão (swift-syntax MacroTesting).
- Geração de `InteractionLog` helpers — **não** no v1.
