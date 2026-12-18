import Foundation
import Security
import SwiftUI

enum CommunityKeychain {
    static func read(_ name: String) throws -> Data? {
        var query = attributes(name)
        query[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw AccountError.storage }
        return data
    }

    static func write(_ value: Data?, name: String) throws {
        let query = attributes(name)
        if let value {
            let changes = [kSecValueData as String: value]
            let update = SecItemUpdate(query as CFDictionary, changes as CFDictionary)
            if update == errSecSuccess { return }
            guard update == errSecItemNotFound else { throw AccountError.storage }
            var item = query
            item[kSecValueData as String] = value
            item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            guard SecItemAdd(item as CFDictionary, nil) == errSecSuccess else { throw AccountError.storage }
        } else {
            let status = SecItemDelete(query as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else { throw AccountError.storage }
        }
    }

    private static func attributes(_ name: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "KittyDrawCoach.Community",
            kSecAttrAccount as String: name,
        ]
    }
}

struct DrawingAccount: Codable {
    let id: UUID
    let key: String
}

enum AccountError: LocalizedError {
    case storage
    case invalidKey
    case accountChanged

    var errorDescription: String? {
        switch self {
        case .storage: "Couldn’t access account settings on this device."
        case .invalidKey: "Enter the 64-character account key."
        case .accountChanged: "The active account changed. Start sync again."
        }
    }
}

@MainActor
final class AccountStore: ObservableObject {
    @Published private(set) var active = try? AccountStore.storedAccount()

    static func storedAccount() throws -> DrawingAccount? {
        guard let data = try CommunityKeychain.read("account") else { return nil }
        return try JSONDecoder().decode(DrawingAccount.self, from: data)
    }

    func create() async throws {
        let data = try await CommunityService.request("account", method: "POST")
        try set(JSONDecoder().decode(DrawingAccount.self, from: data))
    }

    func signIn(_ key: String) async throws {
        let cleaned = key.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard cleaned.count == 64, cleaned.allSatisfy({ "0123456789abcdef".contains($0) }) else {
            throw AccountError.invalidKey
        }
        let data = try await CommunityService.request("account", token: cleaned)
        let profile = try JSONDecoder().decode(Profile.self, from: data)
        try set(DrawingAccount(id: profile.id, key: cleaned))
    }

    func signOut() throws {
        try set(nil)
    }

    private func set(_ account: DrawingAccount?) throws {
        let data = try account.map { try JSONEncoder().encode($0) }
        try CommunityKeychain.write(data, name: "account")
        active = account
    }

    private struct Profile: Decodable { let id: UUID }
}

struct AccountView: View {
    @EnvironmentObject private var account: AccountStore
    @EnvironmentObject private var journal: PracticeStore
    @State private var key = ""
    @State private var busy = false
    @State private var message: String?
    @State private var confirmSync = false

    var body: some View {
        StudioPage {
            if let active = account.active {
                signedIn(active)
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Sign in to sync your private journal and join Community discussions.")
                    SecureField("Account key", text: $key)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .textFieldStyle(.roundedBorder)
                        .disabled(busy)
                    Button("Sign in") {
                        run { try await account.signIn(key); key = "" }
                    }
                    .buttonStyle(PrimaryButton())
                    .disabled(busy || key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    Button("Create account") {
                        run { try await account.create() }
                    }
                    .disabled(busy)
                }
                .modifier(CardSurface())
            }
            if busy { ProgressView() }
            if let message { Text(message).modifier(CardSurface()) }
        }
        .navigationTitle("Account")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func signedIn(_ active: DrawingAccount) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Your account").font(.title2.bold())
            Text("Copy your account key and keep it somewhere private. You can use it to sign in on another device.")
            Button("Copy account key") {
                UIPasteboard.general.setItems(
                    [["public.utf8-plain-text": active.key]],
                    options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(120)]
                )
                message = "Account key copied."
            }
            Button("Sync journal") { confirmSync = true }
                .buttonStyle(PrimaryButton())
                .disabled(busy)
            Button("Sign out") {
                run { try account.signOut() }
            }
            .disabled(busy)
        }
        .modifier(CardSurface())
        .confirmationDialog("Sync your private journal?", isPresented: $confirmSync, titleVisibility: .visible) {
            Button("Sync now") {
                run {
                    try await journal.sync(account: active)
                    message = "Journal synced."
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This sends saved photos, self-checks, and feedback to your private account and restores entries from other devices.")
        }
    }

    private func run(_ action: @escaping @MainActor () async throws -> Void) {
        busy = true
        message = nil
        Task {
            defer { busy = false }
            do { try await action() } catch { message = error.localizedDescription }
        }
    }
}
