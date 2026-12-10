//
//  MCPTokenStore.swift
//  MCPKit
//
//  Created by Aryan Rogye on 11/3/26.
//


import Foundation
import Security

enum MCPTokenError: LocalizedError {
    case failedToGenerateToken(Int32)
    case failedToSaveToken(OSStatus)

    var errorDescription: String? {
        switch self {
        case .failedToGenerateToken(let status):
            "Failed To Generate Token: \(status)"
        case .failedToSaveToken(let status):
            "Failed To Save Token: \(status)"
        }
    }
}

enum MCPTokenStore {
    private static let account = "BearerToken"

    static func generateBearerToken(service: String) throws -> String {
        var bytes = [UInt8](repeating: 0, count: 32)

        let status = SecRandomCopyBytes(
            kSecRandomDefault,
            bytes.count,
            &bytes
        )

        guard status == errSecSuccess else {
            throw MCPTokenError.failedToGenerateToken(status)
        }


        let token = bytes.map { String(format: "%02x", $0) }.joined()

        let result = MCPTokenStore.save(token, service: service)

        guard result == errSecSuccess else {
            throw MCPTokenError.failedToSaveToken(result)
        }

        return token
    }

    static func load(service: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else {
            return nil
        }

        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    static func save(_ token: String, service: String) -> OSStatus {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
            kSecValueData as String: Data(token.utf8)
        ]

        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecDuplicateItem else { return status }

        let existingItem: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let attributes: [String: Any] = [
            kSecValueData as String: Data(token.utf8)
        ]
        return SecItemUpdate(existingItem as CFDictionary, attributes as CFDictionary)
    }
}
