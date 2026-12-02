# SPEC-020 — Estratégia de benchmark e metas de performance

Fase: 0 (baseline) e contínuo  
Módulo: `Benchmarks/`  
Dependências: ADR-001, briefing seção 11

## Contexto

Diferenciais de performance são hipóteses até a Fase 0. Benchmarks em CI com limiar de regressão; comparação com Hummingbird e Vapor no mesmo hardware. `package-benchmark` + `wrk`/`oha` para carga HTTP.

## Objetivo / Não-objetivos

**Objetivo**

- Baseline hello-world e JSON echo.
- Métricas: req/s, p50/p99, alocações/request no hot path.
- Limiar de regressão que falha o CI.
- Documentar overhead do pipeline com N guards.
- Build time com 50+ controllers sintéticos (quando macros existirem).

**Não-objetivos**

- Substituir TechEmpower (submissão é Fase 7).
- Tuning de SO específico sem documentar.
- Aceitar metas inventadas sem baseline.

## API pública (assinaturas)

Não há API de produto. Contratos de tooling:

```
Benchmarks/
  HelloWorld/
  JSONEcho/
  PipelineGuards/
Scripts/
  compare-baseline.sh
docs/specs/baselines/   # resultados versionados (json/md)
```

## Comportamento

1. Fase 0: medir Nestwift spike, Hummingbird, Vapor — mesmo machine, mesmos params de `oha`.
2. Gate: decidir se o diferencial é performance, ergonomia ou ambos (briefing).
3. CI: `package-benchmark` em PRs do core; falha se piorar além do limiar (ex.: +5% p99 ou +N alocações — **placeholders** até baseline).
4. Documentar comando reproduzível no README.
5. Separar benchmarks de WS/SSE (SPEC-018) e codec JSON vs JSONDecoder (SPEC-007).

## Casos de borda e erros

| Caso | Comportamento |
|------|----------------|
| Hardware de CI diferente do laptop | Baselines por runner label |
| Flake de carga | Warmup + N runs; mediana |
| Benchmark sem gate | Proibido após Fase 1 |

## Impacto em performance

Esta spec **define** como medir o impacto das outras.

## Plano de testes

- Job CI dry-run que executa hello benchmark.
- Script compara JSON de baseline e exit code ≠ 0 se regressão.
- Documento de metas atualizado após Fase 0 (substituir placeholders da seção 11).

## Critérios de aceite

- [ ] Baseline Fase 0 publicado em `docs/specs/baselines/` ou equivalente.
- [ ] package-benchmark no repo.
- [ ] Limiar de regressão ativo na Fase 1+.
- [ ] Overhead de N guards medido.
- [ ] Instruções reproduzíveis.

## Perguntas em aberto

- Valores exatos dos limiares (preencher pós Fase 0).
- Incluir banco real só na Fase 7 / TechEmpower.
- Runner self-hosted vs GitHub-hosted para números estáveis.
