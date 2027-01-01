import Foundation
import Security

/// Everything the app keeps.
public struct Kept: Codable, Equatable, Sendable {
    /// What the person called this device. Filled in for the next Mac.
    public var name: String?
    public var macs: [PairedMac]

    public init(name: String? = nil, macs: [PairedMac] = []) {
        self.name = name
        self.macs = macs
    }
}

public protocol Vault: Sendable {
    func load() throws -> Kept
    func save(_ kept: Kept) throws
}

/// One Keychain item, on this device only and readable while it is unlocked (handoff section 4.2).
public struct KeychainVault: Vault {
    public struct Failure: Error { let status: OSStatus }

    public init() {}

    private var item: [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: "com.avgen.app", kSecAttrAccount: "macs", kSecUseDataProtectionKeychain: true]
    }

    public func load() throws -> Kept {
        var found: CFTypeRef?
        let status = SecItemCopyMatching(item.merging([kSecReturnData: true]) { $1 } as CFDictionary, &found)
        if status == errSecItemNotFound { return Kept() }
        guard status == errSecSuccess, let data = found as? Data else { throw Failure(status: status) }
        return try JSONDecoder().decode(Kept.self, from: data)
    }

    public func save(_ kept: Kept) throws {
        let new: [CFString: Any] = [kSecValueData: try JSONEncoder().encode(kept), kSecAttrAccessible: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        var status = SecItemUpdate(item as CFDictionary, new as CFDictionary)
        if status == errSecItemNotFound { status = SecItemAdd(item.merging(new) { $1 } as CFDictionary, nil) }
        guard status == errSecSuccess else { throw Failure(status: status) }
    }
}
