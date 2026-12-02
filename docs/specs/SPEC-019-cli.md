# SPEC-019 — CLI (`nest new`, `generate module|controller|service`)

Fase: 7  
Módulo: `NestwiftCLI`  
Dependências: ADR-009, estrutura do Package na seção 6 do briefing

## Contexto

DX de scaffolding alinhada ao Nest CLI, adaptada a SPM e convenções Nestwift. Binário `nestwift` (nome final sujeito a ADR-009).

## Objetivo / Não-objetivos

**Objetivo**

- `nestwift new <name>`: Package.swift, módulos fonte, exemplo AppModule, README.
- `generate module|controller|service` com arquivos no lugar certo.
- Templates alinhados à API manual/macros da fase corrente.

**Não-objetivos**

- Deploy / monorepo Nx completo.
- Plugin marketplace no v1.
- Substituir SwiftPM.

## API pública (assinaturas)

CLI (não Swift API):

```
nestwift new <package-name> [--macros]
nestwift generate module <Name>
nestwift generate controller <Name> [--path /]
nestwift generate service <Name>
nestwift --version
```

## Comportamento

1. `new` cria árvore mínima executável com hello route.
2. `generate` respeita pastas `Sources/<App>/...` do package gerado.
3. Com `--macros`, usa anotações; sem flag, gera código manual Fase 1.
4. Falha se destino existir / nome inválido Swift.

## Casos de borda e erros

| Caso | Comportamento |
|------|----------------|
| Nome com hífen | Converte para tipo Swift legal |
| Arquivo já existe | Erro; `--force` opcional |
| Fora de package SPM | Erro acionável |

## Impacto em performance

- Irrelevante em runtime; CLI deve ser instantânea para generate.

## Plano de testes

- Snapshot da árvore `new`.
- Generate service cria arquivo compilável.
- Dry-run / temp dir nos testes.

## Critérios de aceite

- [ ] new + três generates.
- [ ] Projeto gerado compila no CI.
- [ ] Docs getting-started apontam para o CLI.

## Perguntas em aberto

- Nome do binário se Nestwift mudar (ADR-009).
- Instalar via `brew` / `mint` / `swift run`.
