//
//  Tool+Keys.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/4/26.
//

import Foundation
import MCP

extension Tool {

    @MainActor
    public struct Keys: Sendable, Identifiable, Hashable {

        nonisolated public static func == (lhs: borrowing MCP.Tool.Keys, rhs: borrowing MCP.Tool.Keys) -> Bool {
            lhs.id == rhs.id
        }

        public let id = UUID()
        public let name: String
        public let description: String
        public let icon: String
        public let tool: Tool

        public init(
            named name: String,
            description: String,
            icon: String,
            parameters: ToolParameter...,
            required: String...
        ) {

            var properties: MCP.Value
            if parameters.isEmpty {
                properties = .object([:])
            } else {
                properties = .object(
                    parameters.reduce(into: [String: MCP.Value]()) { result, parameter in
                        result.merge(parameter.createProperty()) { _, new in new }
                    }
                )
            }

            self.name = name
            self.description = description
            self.icon = icon
            self.tool = Tool(
                name: name,
                description: description,
                inputSchema: .object([
                    "type": "object",
                    "properties": properties,
                    "required": .array(required.map{ .string($0) })
                ]),
            )
        }
    }

    public struct ToolParameter {
        public let name: String
        public let type: String
        public let description: String

        public init(name: String, type: String, description: String) {
            self.name = name
            self.type = type
            self.description = description
        }

        nonisolated func createProperty() -> [String: Value] {
            return [
                name: .object([
                    "type": .string(type),
                    "description": .string(description)
                ])
            ]
        }
    }
}

public extension Tool {
    static subscript(key: Keys) -> Keys {
        key
    }
}
