# SPEC-017 — Auth (JWT, API keys, sessions) como plugin

Fase: 6  
Módulo: `NestwiftAuth`  
Dependências: SPEC-004, SPEC-005, SPEC-012, ADR-005

## Contexto

Autenticação/autorização como plugin: guards reutilizáveis, strategies (JWT, API key, session) e integração com `@Roles` / `RouteMetadata`. Core permanece sem opinião de auth.

## Objetivo / Não-objetivos

**Objetivo**

- `AuthGuard` + strategies pluggable.
- JWT bearer, API keys e sessão cookie mínima.
- Popular `userInfo` / principal no `ExecutionContext`.
- 401/403 via HTTPError.

**Não-objetivos**

- OAuth2/OIDC completo no v1 do plugin (pode ser adapter depois).
- MFA, passkeys.
- ORM de usuários.

## API pública (assinaturas)

```swift
public protocol AuthStrategy: Sendable {
    func authenticate(_ context: inout ExecutionContext) async throws(HTTPError) -> AuthPrincipal?
}

public struct AuthPrincipal: Sendable {
    public var id: String
    public var roles: Set<Role>
    public var claims: [String: String]
}

public struct AuthGuard: Guard {
    public init(strategies: [any AuthStrategy])
    public func canActivate(_ context: inout ExecutionContext) async throws(HTTPError) -> Bool
}

public struct RolesGuard: Guard {
    public func canActivate(_ context: inout ExecutionContext) async throws(HTTPError) -> Bool
}

public struct JWTStrategy: AuthStrategy { /* ... */ }
public struct APIKeyStrategy: AuthStrategy { /* ... */ }
public struct SessionStrategy: AuthStrategy { /* ... */ }

public struct AuthModule: Module {
    public static func forRoot(_ config: AuthConfiguration) -> AuthModule
}
```

## Comportamento

1. `AuthGuard` tenta strategies em ordem; primeira que retorna principal vence.
2. Nenhuma → 401.
3. `RolesGuard` lê `@Roles` da metadata; sem principal → 401; sem role → 403.
4. Principal guardado em `RequestUserInfo` com key tipada.

## Casos de borda e erros

| Caso | Comportamento |
|------|----------------|
| JWT expirado | 401 type específico |
| API key inválida | 401 |
| Rota sem RolesGuard | Só AuthGuard se aplicado |
| Session cookie unsigned | Rejeita |

## Impacto em performance

- Verificar JWT no hot path: medir; preferir libs sem Foundation excessivo ou isolar import.
- Cache de JWKS se aplicável (config).

## Plano de testes

- JWT válido/inválido/expirado.
- API key header.
- RolesGuard matriz de roles.
- Override de strategy via Testing module.

## Critérios de aceite

- [ ] Três strategies mínimas documentadas.
- [ ] Guards integrados ao pipeline.
- [ ] Plugin fora do core.
- [ ] Perguntar antes de dependência JWT fora da seção 4.

## Perguntas em aberto

- Lib JWT preferida no ecossistema Swift.
- Sessões server-side store (memory vs Redis adapter).
