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
    let email: String?
    let expires: Double?

    var expired: Bool {
        guard let expires else { return false }
        return Date().timeIntervalSince1970 * 1000 >= expires
    }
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
        let account = try JSONDecoder().decode(DrawingAccount.self, from: data)
        return account.expired ? nil : account
    }

    enum Action: String { case login, register, link }

    func authenticate(_ action: Action, email: String, password: String) async throws {
        let body = try JSONEncoder().encode(["email": email, "password": password])
        let data = try await CommunityService.request("account/\(action.rawValue)", method: "POST", body: body)
        try set(JSONDecoder().decode(DrawingAccount.self, from: data))
    }

    func signIn(_ key: String) async throws {
        let cleaned = key.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard cleaned.count == 64, cleaned.allSatisfy({ "0123456789abcdef".contains($0) }) else {
            throw AccountError.invalidKey
        }
        let data = try await CommunityService.request("account", token: cleaned)
        let profile = try JSONDecoder().decode(Profile.self, from: data)
        guard profile.email == nil else { throw AccountError.invalidKey }
        try set(DrawingAccount(id: profile.id, key: cleaned, email: nil, expires: nil))
    }

    func monitorExpiration() async {
        guard let current = active, let expires = current.expires else { return }
        let remaining = expires / 1000 - Date().timeIntervalSince1970
        if remaining > 0 {
            do { try await Task.sleep(for: .seconds(remaining)) }
            catch { return }
        }
        guard active?.key == current.key else { return }
        active = nil
        try? CommunityKeychain.write(nil, name: "account")
    }

    func signOut() async throws -> Bool {
        let previous = active
        try set(nil)
        guard let previous, previous.email != nil else { return true }
        let result = try? await CommunityService.request("account/logout", method: "POST", token: previous.key)
        return result != nil
    }

    private func set(_ account: DrawingAccount?) throws {
        let data = try account.map { try JSONEncoder().encode($0) }
        try CommunityKeychain.write(data, name: "account")
        active = account
    }

    private struct Profile: Decodable {
        let id: UUID
        let email: String?
    }
}

struct AccountView: View {
    @EnvironmentObject private var account: AccountStore
    @EnvironmentObject private var journal: PracticeStore
    @State private var key = ""
    @State private var email = ""
    @State private var password = ""
    @State private var confirmation = ""
    @State private var registering = false
    @State private var linking = false
    @State private var legacy = false
    @State private var busy = false
    @State private var message: String?
    @State private var confirmSync = false

    var body: some View {
        StudioPage {
            if let active = account.active {
                signedIn(active)
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Your practice journal").font(.title2.bold())
                    Text("Sign in to sync your drawings across devices.")
                    if legacy {
                        SecureField("Account key", text: $key)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .textFieldStyle(.roundedBorder)
                        Button("Sign in with key") {
                            run {
                                try await account.signIn(key)
                                clearForm()
                            }
                        }
                        .buttonStyle(PrimaryButton())
                        .disabled(key.isEmpty)
                    } else {
                        Picker("Account", selection: $registering) {
                            Text("Sign in").tag(false)
                            Text("Create account").tag(true)
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: registering) { _, _ in
                            password = ""
                            confirmation = ""
                            message = nil
                        }
                        credentials(link: false)
                    }
                    Button(legacy ? "Use email instead" : "Use an existing account key") {
                        clearForm()
                        legacy.toggle()
                        message = nil
                    }
                    .font(.footnote)
                }
                .disabled(busy)
                .modifier(CardSurface())
            }
            if busy { ProgressView() }
            if let message { Text(message).modifier(CardSurface()) }
        }
        .navigationTitle("Account")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func clearForm() {
        key = ""
        email = ""
        password = ""
        confirmation = ""
    }

    private func credentials(link: Bool) -> some View {
        let creating = link || registering
        let validLength = (12...128).contains(password.unicodeScalars.count)
        return VStack(alignment: .leading, spacing: 12) {
            TextField("Email address", text: $email)
                .keyboardType(.emailAddress)
                .textContentType(.username)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            SecureField("Password", text: $password)
                .textContentType(creating ? .newPassword : .password)
            if creating {
                Text("Use 12 to 128 characters.").font(.footnote)
                SecureField("Confirm password", text: $confirmation)
                    .textContentType(.newPassword)
                if !confirmation.isEmpty && password != confirmation {
                    Text("Passwords do not match.").font(.footnote).foregroundStyle(.red)
                }
            }
            Button(link ? "Link email" : (creating ? "Create account" : "Sign in")) {
                run {
                    try await account.authenticate(link ? .link : (creating ? .register : .login),
                                                   email: email, password: password)
                    clearForm()
                    linking = false
                    registering = false
                }
            }
            .buttonStyle(PrimaryButton())
            .disabled(email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                      password.isEmpty || (creating && (!validLength || password != confirmation)))
        }
        .textFieldStyle(.roundedBorder)
        .disabled(busy)
    }

    private func signedIn(_ active: DrawingAccount) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Your account").font(.title2.bold())
            if let email = active.email {
                Text(verbatim: email).textSelection(.enabled)
            } else {
                DisclosureGroup("Add email and password", isExpanded: $linking) {
                    Text("Keep your journal and posts. Your old key will stop working on all devices.")
                        .font(.footnote)
                    credentials(link: true)
                }
                Button("Copy account key") {
                    UIPasteboard.general.setItems(
                        [["public.utf8-plain-text": active.key]],
                        options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(120)]
                    )
                    message = "Account key copied."
                }
            }
            Button("Sync journal") { confirmSync = true }
                .buttonStyle(PrimaryButton())
                .disabled(busy)
            Button("Sign out") {
                run {
                    clearForm()
                    legacy = false
                    linking = false
                    let revoked = try await account.signOut()
                    if !revoked {
                        message = "Signed out locally. The server could not confirm session removal."
                    }
                }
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
