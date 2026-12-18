import SwiftUI

@main
struct KittyDrawCoachApp: App {
    @StateObject private var store = PracticeStore()
    @StateObject private var account = AccountStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(account)
                .onChange(of: account.active?.id, initial: true) { _, id in store.accountID = id }
                .task(id: account.active?.expires) { await account.monitorExpiration() }
                .tint(Theme.accent)
                .preferredColorScheme(.light)
        }
    }
}
