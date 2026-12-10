//
//  DefaultKeys.swift
//  MCPKit
//
//  Created by Aryan Rogye on 12/9/26.
//

import Defaults

extension Defaults.Keys {
    static let enableMCPServer = Key<Bool>(
        "enableMCPServer",
        default: false
    )
    static let mcpIP = Key<String>(
        "mcpIP",
        default: "127.0.0.1"
    )
    static let mcpPort = Key<Int>(
        "mcpPort",
        default: 8080
    )
}
