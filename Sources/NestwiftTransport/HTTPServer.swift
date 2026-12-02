import HTTPTypes
import Logging
import NIOCore
import NIOHTTP1
import NIOPosix
import NestwiftCore
import NestwiftHTTP
import NestwiftRouter

public struct ServerConfiguration: Sendable {
    public var host: String
    public var port: Int
    public var backlog: Int
    public var maxBodyBytes: Int
    public var shutdownGracePeriod: Duration
    public var numberOfThreads: Int

    public init(
        host: String = "0.0.0.0",
        port: Int = 8080,
        backlog: Int = 256,
        maxBodyBytes: Int = 1_048_576,
        shutdownGracePeriod: Duration = .seconds(5),
        numberOfThreads: Int = System.coreCount
    ) {
        self.host = host
        self.port = port
        self.backlog = backlog
        self.maxBodyBytes = maxBodyBytes
        self.shutdownGracePeriod = shutdownGracePeriod
        self.numberOfThreads = numberOfThreads
    }
}

public typealias HTTPHandler = @Sendable (HTTPRequest, ByteBuffer) async -> HTTPResponseEnvelope

/// Minimal HTTP/1.1 server for the Phase 0 spike.
public final class HTTPServer: Sendable {
    private let configuration: ServerConfiguration
    private let handler: HTTPHandler
    private let logger: Logger
    private let state = State()

    public init(
        configuration: ServerConfiguration,
        logger: Logger = Logger(label: "nestwift.transport"),
        handler: @escaping HTTPHandler
    ) {
        self.configuration = configuration
        self.logger = logger
        self.handler = handler
    }

    public convenience init(
        configuration: ServerConfiguration,
        router: Router,
        logger: Logger = Logger(label: "nestwift.transport")
    ) {
        self.init(configuration: configuration, logger: logger) { request, _ in
            let path = request.path ?? "/"
            guard let match = router.match(method: request.method, path: path) else {
                return .notFound()
            }
            return await match.handler(match.params)
        }
    }

    public var listeningPort: Int? {
        get async { await state.boundPort }
    }

    public func start() async throws {
        let group = MultiThreadedEventLoopGroup(numberOfThreads: configuration.numberOfThreads)
        await state.setGroup(group)

        let maxBodyBytes = configuration.maxBodyBytes
        let handler = self.handler
        let logger = self.logger

        let bootstrap = ServerBootstrap(group: group)
            .serverChannelOption(ChannelOptions.backlog, value: Int32(configuration.backlog))
            .serverChannelOption(ChannelOptions.socketOption(.so_reuseaddr), value: 1)
            .childChannelInitializer { channel in
                channel.pipeline.configureHTTPServerPipeline(withErrorHandling: true).flatMap {
                    channel.pipeline.addHandler(
                        HTTPHandlerChannel(
                            maxBodyBytes: maxBodyBytes,
                            handler: handler,
                            logger: logger
                        )
                    )
                }
            }
            .childChannelOption(ChannelOptions.socketOption(.so_reuseaddr), value: 1)
            .childChannelOption(ChannelOptions.maxMessagesPerRead, value: 1)

        do {
            let channel = try await bootstrap.bind(host: configuration.host, port: configuration.port).get()
            let port = channel.localAddress?.port
            await state.setChannel(channel, port: port)
            logger.info("Listening", metadata: [
                "host": "\(configuration.host)",
                "port": "\(port ?? configuration.port)",
            ])
        } catch {
            try await group.shutdownGracefully()
            await state.clear()
            throw NestwiftError.bindFailed(
                host: configuration.host,
                port: configuration.port,
                reason: String(describing: error)
            )
        }
    }

    public func run() async throws {
        try await start()
        await withTaskCancellationHandler {
            await state.waitUntilClosed()
        } onCancel: {
            Task { await self.stop() }
        }
    }

    public func stop() async {
        let grace = configuration.shutdownGracePeriod
        await state.close(grace: grace, logger: logger)
    }
}

// MARK: - Server state

private actor State {
    private var group: EventLoopGroup?
    private var channel: Channel?
    private(set) var boundPort: Int?
    private var closed = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func setGroup(_ group: EventLoopGroup) {
        self.group = group
    }

    func setChannel(_ channel: Channel, port: Int?) {
        self.channel = channel
        self.boundPort = port
    }

    func clear() {
        group = nil
        channel = nil
        boundPort = nil
    }

    func waitUntilClosed() async {
        if closed { return }
        await withCheckedContinuation { continuation in
            waiters.append(continuation)
        }
    }

    func close(grace: Duration, logger: Logger) async {
        guard !closed else { return }
        closed = true
        if let channel {
            do {
                try await channel.close().get()
            } catch {
                logger.warning("Error closing server channel", metadata: ["error": "\(error)"])
            }
        }
        try? await Task.sleep(for: min(grace, .milliseconds(100)))
        if let group {
            try? await group.shutdownGracefully()
        }
        clear()
        for waiter in waiters {
            waiter.resume()
        }
        waiters.removeAll()
    }
}

// MARK: - Channel handler

/// SAFETY (ADR-007): confined to a single NIO Channel / EventLoop for its lifetime.
private final class HTTPHandlerChannel: ChannelInboundHandler, RemovableChannelHandler, @unchecked Sendable {
    typealias InboundIn = HTTPServerRequestPart
    typealias OutboundOut = HTTPServerResponsePart

    private let maxBodyBytes: Int
    private let handler: HTTPHandler
    private let logger: Logger

    private var requestHead: HTTPRequestHead?
    private var body: ByteBuffer?
    private var keepAlive = true
    /// Event-loop confined; set in `handlerAdded`, cleared in `handlerRemoved`.
    private var context: ChannelHandlerContext?

    init(maxBodyBytes: Int, handler: @escaping HTTPHandler, logger: Logger) {
        self.maxBodyBytes = maxBodyBytes
        self.handler = handler
        self.logger = logger
    }

    func handlerAdded(context: ChannelHandlerContext) {
        self.context = context
    }

    func handlerRemoved(context: ChannelHandlerContext) {
        self.context = nil
    }

    func channelRead(context: ChannelHandlerContext, data: NIOAny) {
        switch unwrapInboundIn(data) {
        case .head(let head):
            requestHead = head
            keepAlive = head.isKeepAlive
            body = context.channel.allocator.buffer(capacity: 0)
        case .body(let part):
            guard var buffer = body else { return }
            if buffer.readableBytes + part.readableBytes > maxBodyBytes {
                writeError(status: .payloadTooLarge, body: #"{"error":"payload_too_large"}"#)
                reset()
                return
            }
            var mutablePart = part
            buffer.writeBuffer(&mutablePart)
            body = buffer
        case .end:
            guard let head = requestHead else { return }
            let capturedBody = body ?? context.channel.allocator.buffer(capacity: 0)
            let capturedKeepAlive = keepAlive
            reset()

            let method = HTTPRequest.Method(rawValue: head.method.rawValue) ?? .get
            let httpRequest = HTTPRequest(method: method, scheme: nil, authority: nil, path: head.uri)
            let workHandler = handler
            let logger = logger

            let promise = context.eventLoop.makePromise(of: HTTPResponseEnvelope.self)
            promise.completeWithTask {
                await workHandler(httpRequest, capturedBody)
            }

            // Future is loop-bound; callback runs on the channel's EventLoop.
            promise.futureResult.whenComplete { result in
                switch result {
                case .success(let envelope):
                    self.writeEnvelope(envelope, keepAlive: capturedKeepAlive)
                case .failure(let error):
                    logger.error("Handler failed", metadata: ["error": "\(error)"])
                    self.writeError(status: .internalServerError, body: #"{"error":"internal"}"#)
                }
            }
        }
    }

    private func reset() {
        requestHead = nil
        body = nil
        keepAlive = true
    }

    private func writeEnvelope(_ envelope: HTTPResponseEnvelope, keepAlive: Bool) {
        guard let context else { return }
        var head = HTTPResponseHead(
            version: .http1_1,
            status: HTTPResponseStatus(statusCode: Int(envelope.status.code))
        )
        for field in envelope.headerFields {
            head.headers.add(name: field.name.rawName, value: field.value)
        }
        if !head.headers.contains(name: "content-length") {
            head.headers.add(name: "content-length", value: "\(envelope.body.readableBytes)")
        }
        if keepAlive {
            head.headers.replaceOrAdd(name: "connection", value: "keep-alive")
        } else {
            head.headers.replaceOrAdd(name: "connection", value: "close")
        }

        context.write(wrapOutboundOut(.head(head)), promise: nil)
        if envelope.body.readableBytes > 0 {
            context.write(wrapOutboundOut(.body(.byteBuffer(envelope.body))), promise: nil)
        }
        context.writeAndFlush(wrapOutboundOut(.end(nil)), promise: nil)
        if !keepAlive {
            context.close(promise: nil)
        }
    }

    private func writeError(status: HTTPResponseStatus, body: String) {
        guard let context else { return }
        var buffer = context.channel.allocator.buffer(capacity: body.utf8.count)
        buffer.writeString(body)
        var head = HTTPResponseHead(version: .http1_1, status: status)
        head.headers.add(name: "content-type", value: "application/json; charset=utf-8")
        head.headers.add(name: "content-length", value: "\(buffer.readableBytes)")
        head.headers.add(name: "connection", value: "close")
        context.write(wrapOutboundOut(.head(head)), promise: nil)
        context.write(wrapOutboundOut(.body(.byteBuffer(buffer))), promise: nil)
        context.writeAndFlush(wrapOutboundOut(.end(nil)), promise: nil)
        context.close(promise: nil)
    }
}
