# SPEC-013 — Config tipada

Fase: 5  
Módulo: `NestwiftConfig`  
Dependências: SPEC-006, ADR-001 (maturidade de `swift-configuration`)

## Contexto

`ConfigModule` sobre `swift-configuration` (ou adapter fino se a lib ainda não estiver madura no toolchain). Config tipada injetável; `forRoot` estático. Sem Foundation obrigatório na API pública do módulo se a lib permitir.

## Objetivo / Não-objetivos

**Objetivo**

- Carregar config de ambiente / arquivos via backend escolhido.
- Expor structs tipadas como providers.
- Falhar no boot se chave obrigatória faltar.

**Não-objetivos**

- Hot reload complexo no v1.
- UI de configuração.
- Segredos em vault (adapter futuro).

## API pública (assinaturas)

```swift
public struct ConfigModule: Module {
    public static func forRoot<C: ConfigSchema>(_ schema: C.Type) -> ConfigModule
}

public protocol ConfigSchema: Sendable {
    static func load(from reader: any ConfigReader) throws -> Self
}

public protocol ConfigReader: Sendable {
    func string(_ key: String) throws -> String
    func int(_ key: String) throws -> Int
    func bool(_ key: String) throws -> Bool
}

public enum ConfigError: Error, Sendable {
    case missing(key: String)
    case typeMismatch(key: String, expected: String)
}
```

## Comportamento

1. `forRoot` registra `C` como singleton provider.
2. Load no boot; missing key → erro acionável.
3. Overrides de teste via SPEC-005 `overrideProvider(C.self, useValue:)`.

## Casos de borda e erros

| Caso | Comportamento |
|------|----------------|
| Env vazio para opcional | Default do schema |
| Int inválido | `typeMismatch` |
| Precedência env vs file | Documentar ordem (env vence) |

## Impacto em performance

- Só boot; hot path lê struct já materializada.

## Plano de testes

- Load feliz; missing key.
- Override em teste com valor fixo.
- Spike de maturidade de `swift-configuration` documentado no PR.

## Critérios de aceite

- [ ] ConfigModule.forRoot tipado.
- [ ] Falha clara no boot.
- [ ] Integração com override de testes.
- [ ] Dependência fora da seção 4 do briefing só após confirmação.

## Perguntas em aberto

- Confirmar `swift-configuration` no toolchain (briefing seção 4).
- Formatos: só env no v1 ou também JSON/YAML file.
