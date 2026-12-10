//
//  MCPManager.swift
//  MCPKit
//
//  Created by Aryan Rogye on 11/1/26.
//

import Foundation
import MCP
import Defaults
import Hummingbird
import HTTPTypes

@Observable
@MainActor
public final class MCPManager {

    public var isEnabled: Bool = Defaults[.enableMCPServer] {
        didSet {
            Defaults[.enableMCPServer] = isEnabled

            if isEnabled {
                startServer()
            } else {
                stopServer()
                error = nil
            }
        }
    }

    public var mcpIP: String = Defaults[.mcpIP] {
        didSet {
            guard oldValue != mcpIP else { return }
            Defaults[.mcpIP] = mcpIP

            if isEnabled {
                stopServer {
                    guard self.isEnabled else { return }
                    self.startServer()
                }
            }
        }
    }

    public var mcpPort: Int = Defaults[.mcpPort] {
        didSet {
            guard oldValue != mcpPort else { return }
            Defaults[.mcpPort] = mcpPort

            if isEnabled {
                stopServer {
                    guard self.isEnabled else { return }
                    self.startServer()
                }
            }
        }
    }

    let serverName: String
    let serverVersion: String
    let instructions: String
    let bearerKeychainTokenServiceName: String

    public var bearerToken: String?

    var startServerTask: Task<Void, Never>?
    var stopServerTask: Task<Void, Never>?
    var server: Server?
    var applicationServer: Application<RouterResponder<BasicRequestContext>>?

    public var error: String?
    public var bearerError: String?

    private var mcpActions: [UUID: @Sendable (CallTool.Parameters) async throws -> CallTool.Result] = [:]
    public private(set) var tools: [Tool.Keys]

    public func registerAction(for id: UUID, action: @Sendable @escaping (CallTool.Parameters) async throws -> CallTool.Result) {
        self.mcpActions[id] = action
    }

    public init(
        serverName: String,
        serverVersion: String,
        instructions: String = "",
        bearerKeychainTokenServiceName: String,
        tools: [Tool.Keys]
    ) {
        self.serverName = serverName
        self.serverVersion = serverVersion
        self.instructions = instructions
        self.bearerKeychainTokenServiceName = bearerKeychainTokenServiceName
        self.tools = tools
        self.bearerToken = MCPTokenStore.load(service: bearerKeychainTokenServiceName)
    }

    public func startIfEnabled() {
        if isEnabled {
            stopServer { [weak self] in
                guard let self else { return }
                self.startServer()
            }
        }
    }

    public func startServer() {
        guard isEnabled else { return }
        guard startServerTask == nil else { return }
        guard server == nil else { return }
        guard applicationServer == nil else { return }

        if bearerToken == nil {
            do {
                self.bearerToken = try generateBearerToken()
                self.bearerError = nil
            } catch {
                self.error = "Error Starting Server: \(error.localizedDescription)"
                return
            }
        }

        self.error = nil
        print("Starting MCP Server")

        server = Server(
            name: serverName,
            version: serverVersion,
            instructions: instructions,
            capabilities: .init(
                tools: .init(listChanged: true)
            ),
        )

        let transport = StatelessHTTPServerTransport()
        let router = Router()
        router.registerMCP(with: transport) { [weak self] in
            await self?.bearerToken
        }

        applicationServer = Application(
            router: router,
            configuration: .init(address: .hostname(mcpIP, port: mcpPort))
        )

        guard let server else { return }
        guard let applicationServer else { return }

        startServerTask = Task {
            do {
                await registerMethodHandlers(for: server)

                try await server.start(transport: transport)
                // Stateless HTTP clients initialize independently, including on reconnect.
                // The SDK's default handler only accepts one initialization per Server.
                let capabilities = await server.capabilities
                await server.withMethodHandler(Initialize.self) { params in
                    Initialize.Result(
                        protocolVersion: MCP.Version.supported.contains(params.protocolVersion)
                            ? params.protocolVersion : MCP.Version.latest,
                        capabilities: capabilities,
                        serverInfo: Server.Info(name: self.serverName, version: self.serverVersion)
                    )
                }
                print("Started MCP Server")

                do {
                    print("Started HTTP Server")
                    try await applicationServer.runService()
                } catch {
                    self.error = "HTTP server failed: \(String(reflecting: error))"
                    print("HTTP server failed: \(String(reflecting: error))")
                }
            } catch {
                self.error = "Error Starting Server: \(String(reflecting: error))"
                print("Error Starting Server: \(String(reflecting: error))")
            }
        }
    }

    public func stopServer(completionHandler: @escaping () -> Void = {}) {
        let runningTask = startServerTask
        let runningServer = server

        startServerTask = nil
        server = nil
        applicationServer = nil

        runningTask?.cancel()

        stopServerTask = Task {
            await runningServer?.stop()
            await runningTask?.value

            completionHandler()
            print("Stopped MCP and HTTP servers")
        }
    }

    private func generateBearerToken() throws -> String {
        return try MCPTokenStore.generateBearerToken(service: bearerKeychainTokenServiceName)
    }

    public func loadNewBearerToken() {
        do {
            self.bearerToken = try MCPTokenStore.generateBearerToken(service: bearerKeychainTokenServiceName)
            self.bearerError = nil
        } catch {
            self.bearerError = error.localizedDescription
        }
    }
}

extension MCPManager: Sendable {
    func registerMethodHandlers(for server: Server) async {
        let tools = tools
        await server.withMethodHandler(ListTools.self) { _ in
            let tools = tools.map(\.tool)
            return .init(tools: tools)
        }

        await server.withMethodHandler(CallTool.self) { params in
            guard let tool = tools.first(where: { $0.name == params.name }) else {
                return .init(
                    content: [.text(
                        text: "Unknown tool",
                        annotations: .none,
                        _meta: .none
                    )],
                    isError: true
                )
            }

            if let action = await self.mcpActions[tool.id] {
                /// Thrown errors become a normal tool result with `isError: true`,
                /// so the agent can read the message instead of getting a JSON-RPC failure.
                do {
                    return try await action(params)
                } catch {
                    return .init(
                        content: [.text(text: error.localizedDescription, annotations: .none, _meta: .none)],
                        isError: true
                    )
                }
            } else {
                return .init(
                    content: [.text(text: "Tool Action Not Set By Developer", annotations: .none, _meta: .none)],
                    isError: true
                )
            }
        }
    }
}
