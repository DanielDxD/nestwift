# SPEC-014 — Observabilidade (logs, métricas, tracing, request-id)

Fase: 5  
Módulo: `NestwiftCore` / `NestwiftHTTP` / plugins  
Dependências: SPEC-001, SPEC-002, stack `swift-log` / `swift-metrics` / `swift-distributed-tracing`

## Contexto

Request-id, logs estruturados, métricas de request e spans de tracing sem custo escondido desnecessário no hot path. Integração com o ecossistema Swift oficial.

## Objetivo / Não-objetivos

**Objetivo**

- Propagar `requestID` (SPEC-002) em logs e response header.
- Métricas: requests, latência, status.
- Tracing: span por request; opcional por handler.
- Logger injetável via DI.

**Não-objetivos**

- Backend proprietário de APM.
- Sampling UI.
- Substituir swift-log/metrics/tracing.

## API pública (assinaturas)

```swift
public struct ObservabilityModule: Module {
    public static func forRoot(_ config: ObservabilityConfiguration) -> ObservabilityModule
}

public struct ObservabilityConfiguration: Sendable {
    public var requestIDHeader: String // default "x-request-id"
    public var metricsPrefix: String
    public var tracingEnabled: Bool
}

public protocol RequestLogger: Sendable {
    func log(_ level: Logger.Level, _ message: String, metadata: Logger.Metadata)
}

public struct RequestMetrics: Sendable {
    public func recordRequest(status: HTTPResponse.Status, duration: Duration)
}
```

## Comportamento

1. Se inbound trouxer header de request-id, reutiliza; senão gera.
2. Echo do id no response header.
3. Span raiz no transport; atributos method, path template, status.
4. Logs de erro incluem request-id.
5. Métricas histograma de latência + contadores por status class.

## Casos de borda e erros

| Caso | Comportamento |
|------|----------------|
| Tracing desligado | Zero spans; sem crash |
| Header request-id inválido / muito longo | Gera novo; log debug |
| High cardinality path | Usar template da rota, não path cru |

## Impacto em performance

- Medir overhead com tracing on/off (SPEC-020).
- Evitar alocar metadata pesada no happy path de log info desnecessário.

## Plano de testes

- Request-id echo.
- Métricas incrementam em handler stub.
- Span criado quando enabled (backend in-memory de teste).

## Critérios de aceite

- [ ] Request-id end-to-end.
- [ ] Métricas básicas.
- [ ] Tracing opcional.
- [ ] Logger resolvível via container.

## Perguntas em aberto

- Formato do id (UUID vs ULID) — alinhado a SPEC-002.
- Export OTLP no v1 ou só hooks.
