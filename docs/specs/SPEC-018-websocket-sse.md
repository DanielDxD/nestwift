# SPEC-018 — WebSocket / SSE

Fase: 6  
Módulo: `NestwiftTransport` / plugin  
Dependências: SPEC-001, SPEC-004  
Nota: fora do núcleo v1 mínimo; HTTP/2/TLS podem acompanhar esta fase

## Contexto

WebSocket e Server-Sent Events para push. Não bloqueiam Fases 0–5. Upgrade HTTP/1.1 e streams SSE com backpressure NIO.

## Objetivo / Não-objetivos

**Objetivo**

- Registrar handlers WebSocket por path.
- SSE com eventos tipados e disconnect limpo.
- Reusar guards no handshake quando possível.

**Não-objetivos**

- GraphQL subscriptions.
- Socket.IO protocolo.
- Cluster de broadcast distribuído no v1.

## API pública (assinaturas)

```swift
public protocol WebSocketHandler: Sendable {
    func onOpen(_ session: WebSocketSession) async
    func onMessage(_ session: WebSocketSession, message: WebSocketMessage) async
    func onClose(_ session: WebSocketSession, code: UInt16?) async
}

public struct WebSocketSession: Sendable {
    public func send(_ message: WebSocketMessage) async throws
    public func close() async
}

public enum WebSocketMessage: Sendable {
    case text(String)
    case binary(ByteBuffer)
}

public protocol SSEHandler: Sendable {
    func stream(context: ExecutionContext) -> AsyncStream<SSEEvent>
}

public struct SSEEvent: Sendable {
    public var id: String?
    public var event: String?
    public var data: ByteBuffer
}
```

## Comportamento

1. Rota WS: upgrade; falha de guard → HTTP error antes do upgrade.
2. Mensagens text/binary; close codes.
3. SSE: `Content-Type: text/event-stream`; cancela stream no disconnect.
4. Graceful shutdown fecha sessões ativas.

## Casos de borda e erros

| Caso | Comportamento |
|------|----------------|
| Upgrade sem headers corretos | 400 |
| Cliente some | onClose; sem leak de session |
| SSE lento | Backpressure via AsyncStream |

## Impacto em performance

- Benchmarks separados do HTTP request/response (SPEC-020).
- Evitar buffer unbounded por sessão.

## Plano de testes

- Echo WebSocket.
- Guard nega upgrade.
- SSE envia N eventos e completa.
- Shutdown fecha sessões.

## Critérios de aceite

- [ ] WS echo + SSE mínimo.
- [ ] Integração com shutdown.
- [ ] Documentação de limites.

## Perguntas em aberto

- HTTP/2 + WS (RFC) no mesmo release ou só HTTP/1.1 upgrade.
- API de rooms/broadcast local.
