import Foundation
import Security

/// 优先使用本机 Keychain（不进入 iCloud 备份）；若重签名缺失 Keychain 权限（如 -34018），
/// 自动回退至 Application Support 私有保护文件并做校验，确保密钥不丢失。
enum SecureKeyStore {
    private static let service = "com.chruix.chatdemo.secure"
    private static let lock = NSLock()

    private static var fallbackFileURL: URL? {
        guard let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        return dir.appendingPathComponent("sola-secure-keys.plist")
    }

    static func get(_ account: String) -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecSuccess,
           let data = result as? Data,
           let value = String(data: data, encoding: .utf8),
           !value.isEmpty {
            return value
        }
        return readFallback(account) ?? ""
    }

    @discardableResult
    static func set(_ account: String, _ value: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
        if value.isEmpty {
            _ = writeFallback(account, nil)
            return true
        }
        guard let data = value.data(using: .utf8) else {
            return false
        }
        let attributes: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        let status = SecItemAdd(attributes as CFDictionary, nil)
        if status == errSecSuccess {
            _ = writeFallback(account, nil)
            return true
        }
        return writeFallback(account, value)
    }

    private static func readFallback(_ account: String) -> String? {
        lock.lock()
        defer { lock.unlock() }
        guard let url = fallbackFileURL,
              let data = try? Data(contentsOf: url),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: String] else {
            return nil
        }
        return plist[account]
    }

    @discardableResult
    private static func writeFallback(_ account: String, _ value: String?) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard let url = fallbackFileURL else { return false }
        let dir = url.deletingLastPathComponent()
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            var dict: [String: String] = [:]
            if let existing = try? Data(contentsOf: url),
               let plist = try? PropertyListSerialization.propertyList(from: existing, options: [], format: nil) as? [String: String] {
                dict = plist
            }
            if let value, !value.isEmpty {
                dict[account] = value
            } else {
                dict.removeValue(forKey: account)
            }
            let encoded = try PropertyListSerialization.data(fromPropertyList: dict, format: .binary, options: 0)
            try encoded.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            var resourceValues = URLResourceValues()
            resourceValues.isExcludedFromBackup = true
            var mutableURL = url
            try? mutableURL.setResourceValues(resourceValues)
            return true
        } catch {
            return false
        }
    }
}

enum SolaPersistence {
    private static var supportDirectory: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("Sola", isDirectory: true)
    }

    private static var settingsURL: URL? {
        supportDirectory?.appendingPathComponent("sola-settings.json")
    }

    private static var sessionsURL: URL? {
        supportDirectory?.appendingPathComponent("sola-sessions.json")
    }

    static func loadSettings() -> PersistedSettings {
        guard let url = settingsURL,
              let data = try? Data(contentsOf: url),
              var decoded = try? JSONDecoder().decode(PersistedSettings.self, from: data) else {
            var initial = PersistedSettings.default
            initial.apiConfigs = initial.apiConfigs.map { config in
                var copy = config
                if copy.apiKey.isEmpty {
                    copy.apiKey = SecureKeyStore.get("api:\(copy.id)")
                }
                return copy
            }
            return initial
        }

        if decoded.apiConfigs.isEmpty {
            decoded.apiConfigs = [.defaultDeepSeek()]
        }
        decoded.apiConfigs = decoded.apiConfigs.map { config in
            var copy = config
            let secure = SecureKeyStore.get("api:\(copy.id)")
            if !secure.isEmpty {
                copy.apiKey = secure
            }
            return copy
        }
        if !decoded.apiConfigs.contains(where: { $0.id == decoded.activeApiId }) {
            decoded.activeApiId = decoded.apiConfigs[0].id
        }
        return decoded
    }

    static func saveSettings(_ settings: PersistedSettings) {
        guard let dir = supportDirectory, let url = settingsURL else { return }
        var redacted = settings
        redacted.apiConfigs = settings.apiConfigs.map { config in
            var copy = config
            let ok = SecureKeyStore.set("api:\(config.id)", config.apiKey)
            if ok {
                // 回读校验确认安全存储可读后再脱敏配置 JSON
                if config.apiKey.isEmpty || SecureKeyStore.get("api:\(config.id)") == config.apiKey {
                    copy.apiKey = ""
                }
            }
            return copy
        }
        UserDefaults.standard.set(settings.biometricLockEnabled, forKey: "sola.biometricLock")
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted]
            let data = try encoder.encode(redacted)
            try data.write(to: url, options: [.atomic])
            excludeFromBackup(url)
        } catch {
            // 保持静默，不中断主界面交互
        }
    }

    static func loadSessions() -> [ChatSession] {
        guard let url = sessionsURL,
              let data = try? Data(contentsOf: url) else {
            return []
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard var decoded = try? decoder.decode([ChatSession].self, from: data) else {
            return []
        }
        for i in decoded.indices {
            for j in decoded[i].messages.indices {
                decoded[i].messages[j].isStreaming = false
            }
        }
        return decoded
    }

    static func saveSessions(_ sessions: [ChatSession]) {
        guard let dir = supportDirectory, let url = sessionsURL else { return }
        let cleaned = sessions.map { session -> ChatSession in
            var copy = session
            copy.messages = session.messages.map { message in
                var m = message
                m.isStreaming = false
                return m
            }
            return copy
        }
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(cleaned)
            try data.write(to: url, options: [.atomic])
            excludeFromBackup(url)
        } catch {
            // 保持静默
        }
    }

    static func exportBackupJSON(sessions: [ChatSession]) -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try? encoder.encode(sessions)
    }

    private static func excludeFromBackup(_ url: URL) {
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var copy = url
        try? copy.setResourceValues(values)
    }
}
