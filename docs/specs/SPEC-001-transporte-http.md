# SPEC-001 — Transporte e servidor HTTP

Fase: 0 / 1  
Módulo: `NestwiftTransport`  
Dependências: ADR-001, ADR-002, SPEC-002

## Contexto

O transporte é a borda com a rede: aceitar conexões, decodificar HTTP/1.1, entregar requests ao pipeline e devolver responses. Usa SwiftNIO (`NIOAsyncChannel`) e `swift-service-lifecycle` para graceful shutdown. HTTP/2 e TLS ficam para fases posteriores (proxy reverso é aceitável no v1).

## Objetivo / Não-objetivos

**Objetivo**

- Servidor HTTP/1.1 com listen, accept, leitura/escrita e shutdown gracioso.
- Integração com lifecycle (start/stop signals).
- Entregar `HTTPRequest` + body stream ao router/pipeline e escrever a response.

**Não-objetivos**

- HTTP/2, TLS terminado no processo, WebSocket upgrade (SPEC-018).
- Lógica de rota, DI ou codec JSON (outros módulos).
- Windows.

## API pública (assinaturas)

```swift
public struct ServerConfiguration: Sendable {
    public var host: String
    public var port: Int
    public var backlog: Int
    public var maxBodyBytes: Int
    public var shutdownGracePeriod: Duration
}

public protocol HTTPServer: Sendable {
    func start() async throws
    func stop() async
    var listeningAddress: SocketAddress? { get async }
}

public protocol ConnectionHandler: Sendable {
    func handle(
        request: HTTPRequest,
        body: ByteBuffer,
        channel: any InboundChannel
    ) async throws -> HTTPResponseEnvelope
}

public struct NestwiftFactory {
    public static func create<M: Module>(
        _ root: M,
        configuration: ServerConfiguration
    ) async throws -> Application
}

public struct Application: Sendable {
    public func listen(host: String = "0.0.0.0", port: Int) async throws
    public func shutdown() async
}
```

## Comportamento

1. `listen` cria `EventLoopGroup` (um event loop por núcleo, configurável), bind e accept loop.
2. Cada conexão usa `NIOAsyncChannel` para frames HTTP/1.1.
3. Request completo (headers + body até `maxBodyBytes`) é passado ao `ConnectionHandler` registrado pelo bootstrap.
4. Response é escrita; keep-alive respeitado conforme headers.
5. `shutdown`: para de aceitar, drena conexões até `shutdownGracePeriod`, depois cancela o restante.
6. Sinais SIGINT/SIGTERM via `swift-service-lifecycle` disparam shutdown.

## Casos de borda e erros

| Caso | Comportamento |
|------|----------------|
| Porta em uso | Erro de boot acionável (qual host:port) |
| Body > `maxBodyBytes` | 413 ou close; não bufferiza além do limite |
| Cliente some no meio | Cancela handler; sem crash do accept loop |
| Shutdown no meio de request | Tenta completar até o grace period |
| Headers inválidos | 400 e fecha ou responde conforme política HTTP/1.1 |

## Impacto em performance

- Zero hop desnecessário entre executors no happy path.
- Reuso de buffers por conexão.
- Meta: baseline Fase 0 vs Hummingbird/Vapor no mesmo hardware (SPEC-020).

## Plano de testes

- Bind em porta efêmera; GET `/` retorna 200.
- Body grande acima do limite → rejeição.
- Graceful shutdown: request em voo completa; novos connects falham.
- Teste de integração com handler stub (sem DI completo).
- Linux + macOS no CI.

## Critérios de aceite

- [ ] HTTP/1.1 hello-world com NIOAsyncChannel.
- [ ] Graceful shutdown com lifecycle.
- [ ] Limite de body configurável.
- [ ] Sem Foundation no caminho do transport core (ADR-002).
- [ ] Documentado como subir e parar o servidor.

## Perguntas em aberto

- TLS no processo vs só proxy (seção 15 do briefing).
- Valor padrão exato de `maxBodyBytes` e grace period.
