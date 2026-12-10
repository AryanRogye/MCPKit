//
//  Router+registerMCP.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/1/26.
//

#if canImport(Hummingbird)
#if canImport(HTTPTypes)
#if canImport(MCP)
import Hummingbird
import HTTPTypes
import MCP
import Foundation

extension Router<BasicRequestContext> {
    func registerMCP(
        with transport: StatelessHTTPServerTransport,
        bearerToken: @escaping @Sendable () async -> String?
    ) {
        post("/mcp") { request, _ -> Response in
            guard let token = await bearerToken(),
                  !token.isEmpty,
                  request.headers[.authorization] == "Bearer \(token)" else {
                return Response(
                    status: .unauthorized,
                    headers: [.wwwAuthenticate: "Bearer"]
                )
            }

            let buffer = try await request.body.collect(upTo: 1_048_576)

            var headers: [String: String] = [:]
            for field in request.headers {
                headers[field.name.canonicalName] = field.value
            }

            // Hummingbird request → MCP request
            let mcpRequest = MCP.HTTPRequest(
                method: "POST",
                headers: headers,
                body: Data(buffer.readableBytesView),
                path: "/mcp"
            )

            let mcpResponse = await transport.handleRequest(mcpRequest)

            // MCP response → Hummingbird response
            var response = Response(
                status: .init(code: mcpResponse.statusCode)
            )

            for (name, value) in mcpResponse.headers {
                if let fieldName = HTTPField.Name(name) {
                    response.headers[fieldName] = value
                }
            }

            if let data = mcpResponse.bodyData {
                response.body = .init(
                    byteBuffer: ByteBuffer(bytes: data)
                )
            }

            return response
        }
    }
}
#endif
#endif
#endif
