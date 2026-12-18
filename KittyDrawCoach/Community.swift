import Foundation
import SwiftUI
import UIKit

struct CommunityPost: Decodable, Identifiable {
    let id: UUID
    let lessonID: String
    let publishedAt: Date
    let isMine: Bool
    let votes: Int
    let voted: Bool
}

struct DrawingComment: Decodable, Identifiable {
    let id: UUID
    let body: String
    let createdAt: Date
    let isMine: Bool
}

enum DrawingReportReason: String, CaseIterable, Identifiable {
    case personalInformation = "personal_information"
    case inappropriateContent = "inappropriate_content"
    case other

    var id: Self { self }
    var title: String {
        switch self {
        case .personalInformation: "Personal information"
        case .inappropriateContent: "Inappropriate content"
        case .other: "Something else"
        }
    }
}

extension Notification.Name {
    static let communityPostsChanged = Notification.Name("KittyDrawCoach.communityPostsChanged")
    static let openCommunity = Notification.Name("KittyDrawCoach.openCommunity")
}

@MainActor
enum CommunityService {
    static var endpoint: URL? {
        if let value = Bundle.main.object(forInfoDictionaryKey: "CommunityEndpoint") as? String,
           let url = URL(string: value), url.scheme == "https", url.host != nil {
            return url
        }
        #if DEBUG && targetEnvironment(simulator)
        return URL(string: "http://localhost:8790/community")
        #else
        return nil
        #endif
    }

    private static let session = URLSession(configuration: .ephemeral)

    static func posts(ranked: Bool) async throws -> [CommunityPost] {
        let data = try await request(ranked ? "ranking" : "posts")
        return try decoder.decode([CommunityPost].self, from: data)
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let value = try decoder.singleValueContainer().decode(String.self)
            return try Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(value)
        }
        return decoder
    }

    static func toggleLike(for post: CommunityPost) async throws -> CommunityPost {
        let data = try await request("posts/\(post.id)/vote", method: post.voted ? "DELETE" : "PUT")
        return try decoder.decode(CommunityPost.self, from: data)
    }

    static func comments(for id: UUID) async throws -> [DrawingComment] {
        let data = try await request("posts/\(id)/comments")
        return try decoder.decode([DrawingComment].self, from: data)
    }

    static func comment(_ text: String, id: UUID, on post: UUID) async throws -> [DrawingComment] {
        let body = try JSONEncoder().encode(CommentSubmission(id: id, body: text))
        let data = try await request("posts/\(post)/comments", method: "POST", body: body)
        return try decoder.decode([DrawingComment].self, from: data)
    }

    static func removeComment(_ id: UUID) async throws {
        _ = try await request("comments/\(id)", method: "DELETE")
    }

    static func report(id: UUID, isComment: Bool, reason: DrawingReportReason) async throws {
        let path = isComment ? "comments" : "posts"
        let body = try JSONEncoder().encode(["reason": reason.rawValue])
        _ = try await request("\(path)/\(id)/report", method: "POST", body: body)
    }

    static func status(for entry: PracticeEntry) async throws -> ShareStatus {
        let data = try await request("sessions/\(entry.id)")
        return try JSONDecoder().decode(ShareStatus.self, from: data)
    }

    static func publish(_ entry: PracticeEntry, photo: UIImage) async throws -> UUID {
        let scale = min(1, 1200 / max(photo.size.width, photo.size.height))
        let size = CGSize(width: photo.size.width * scale, height: photo.size.height * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        let cleanImage = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            photo.draw(in: CGRect(origin: .zero, size: size))
        }
        guard let jpeg = cleanImage.jpegData(compressionQuality: 0.82) else {
            throw CommunityError.unavailable
        }
        let body = try JSONEncoder().encode(Submission(lesson: entry.lessonID, photo: jpeg))
        let data = try await request("sessions/\(entry.id)", method: "PUT", body: body)
        guard let postID = try JSONDecoder().decode(ShareStatus.self, from: data).postID else {
            throw CommunityError.unavailable
        }
        return postID
    }

    static func remove(_ id: UUID) async throws {
        _ = try await request("posts/\(id)", method: "DELETE")
    }

    static func photo(for id: UUID) async throws -> UIImage {
        let data = try await request("posts/\(id)/photo")
        guard let image = UIImage(data: data) else { throw CommunityError.unavailable }
        return image
    }

    static func request(_ path: String, method: String = "GET", body: Data? = nil, token: String? = nil) async throws -> Data {
        guard let endpoint else { throw CommunityError.unavailable }
        var request = URLRequest(url: endpoint.appendingPathComponent(path), timeoutInterval: 15)
        request.httpMethod = method
        let installation = try installationToken()
        let authorization = try token ?? AccountStore.storedAccount()?.key ?? installation
        request.setValue("Bearer \(authorization)", forHTTPHeaderField: "Authorization")
        request.setValue(installation, forHTTPHeaderField: "X-Installation-ID")
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = body
        }
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw CommunityError.unavailable }
        guard (200...299).contains(http.statusCode) else {
            if let issue = try? JSONDecoder().decode(ServerIssue.self, from: data) {
                throw CommunityError.message(issue.error)
            }
            throw CommunityError.unavailable
        }
        return data
    }

    private static func installationToken() throws -> String {
        if let data = try CommunityKeychain.read("installation"),
           let token = String(data: data, encoding: .utf8) {
            return token
        }
        let token = UUID().uuidString
        try CommunityKeychain.write(Data(token.utf8), name: "installation")
        return token
    }

    struct ShareStatus: Decodable {
        let postID: UUID?
        let hidden: Bool
    }

    private struct ServerIssue: Decodable { let error: String }
    private struct CommentSubmission: Encodable { let id: UUID; let body: String }

    private struct Submission: Encodable {
        let lesson: String
        let photo: Data
    }

    private enum CommunityError: LocalizedError {
        case unavailable
        case message(String)

        var errorDescription: String? {
            switch self {
            case .unavailable: "Couldn’t reach Community. Try again."
            case .message(let text): text
            }
        }
    }
}

struct CommunityView: View {
    let isActive: Bool
    @EnvironmentObject private var account: AccountStore
    @State private var posts: [CommunityPost] = []
    @State private var ranked = false
    @State private var isLoading = true
    @State private var loadFailed = false
    @State private var revision = 0
    @State private var currentLoad: UUID?

    var body: some View {
        StudioPage {
            Text("Community drawings")
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
            Picker("Browse drawings", selection: $ranked) {
                Text("Recent").tag(false)
                Text("Top drawings").tag(true)
            }
            .pickerStyle(.segmented)
            if CommunityService.endpoint == nil {
                Text("Community is currently unavailable.")
                    .modifier(CardSurface())
            } else if isLoading && posts.isEmpty {
                ProgressView("Loading drawings…")
                    .modifier(CardSurface())
            } else if loadFailed {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Couldn’t connect to Community.")
                    Button("Try again") { revision += 1 }
                }
                .modifier(CardSurface())
            } else if posts.isEmpty {
                Text(ranked ? "Drawings with likes will appear here." : "No drawings have been shared yet. Open a saved drawing in Journal to share it here.")
                    .modifier(CardSurface())
            } else {
                LazyVStack(alignment: .leading, spacing: 16) {
                    ForEach(Array(posts.enumerated()), id: \.element.id) { index, post in
                        CommunityDrawingCard(
                            post: post,
                            rank: ranked ? index + 1 : nil,
                            onLiked: { updated in
                                if let position = posts.firstIndex(where: { $0.id == updated.id }) {
                                    posts[position] = updated
                                }
                                revision += 1
                            },
                            onRemoved: { id in
                                posts.removeAll { $0.id == id }
                                revision += 1
                            }
                        )
                    }
                }
            }
        }
        .navigationTitle("Community")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await load() }
        .toolbar {
            if CommunityService.endpoint != nil {
                NavigationLink {
                    AccountView()
                } label: {
                    Label("Account", systemImage: "person.crop.circle")
                }
                Button {
                    revision += 1
                } label: {
                    Label("Refresh drawings", systemImage: "arrow.clockwise")
                }
                .disabled(isLoading)
            }
        }
        .onChange(of: ranked) { _, _ in posts = [] }
        .onReceive(NotificationCenter.default.publisher(for: .communityPostsChanged)) { _ in revision += 1 }
        .onReceive(NotificationCenter.default.publisher(for: .openCommunity)) { _ in ranked = false }
        .task(id: FeedRequest(active: isActive, ranked: ranked, account: account.active?.id, revision: revision)) {
            if isActive { await load() }
        }
    }

    private func load() async {
        guard CommunityService.endpoint != nil else { return }
        let loadID = UUID()
        currentLoad = loadID
        isLoading = true
        defer { if currentLoad == loadID { isLoading = false } }
        do {
            let result = try await CommunityService.posts(ranked: ranked)
            guard !Task.isCancelled, currentLoad == loadID else { return }
            posts = result
            loadFailed = false
        } catch {
            if !Task.isCancelled, currentLoad == loadID { loadFailed = true }
        }
    }

    private struct FeedRequest: Equatable {
        let active: Bool
        let ranked: Bool
        let account: UUID?
        let revision: Int
    }
}

private struct CommunityDrawingCard: View {
    let post: CommunityPost
    let rank: Int?
    let onLiked: (CommunityPost) -> Void
    let onRemoved: (UUID) -> Void
    @State private var photo: UIImage?
    @State private var imageFailed = false
    @State private var liking = false
    @State private var likeError: String?
    @State private var confirmRemoval = false
    @State private var removing = false
    @State private var removalFailed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            let lesson = Lesson.find(post.lessonID)
            if let rank {
                Text("Rank \(rank)").font(.caption.weight(.semibold)).foregroundStyle(Theme.accent)
            }
            Text(lesson?.title ?? "Drawing practice").font(.headline)
            if post.isMine {
                Text("Your drawing")
                    .font(.subheadline)
                    .foregroundStyle(Theme.accent)
            }
            if let photo {
                DrawingPreview(photo: photo, focus: nil, label: "Shared drawing")
            } else if imageFailed {
                Button("Reload photo") { Task { await loadPhoto() } }
            } else {
                ProgressView("Loading photo…")
            }
            Text(post.publishedAt, format: .dateTime.day().month(.abbreviated).year().locale(Locale(identifier: "en")))
                .font(.caption)
                .foregroundStyle(Theme.muted)
            HStack(spacing: 16) {
                DrawingHeart(post: post, busy: liking) {
                    liking = true
                    likeError = nil
                    Task {
                        defer { liking = false }
                        do {
                            onLiked(try await CommunityService.toggleLike(for: post))
                        } catch {
                            likeError = error.localizedDescription
                        }
                    }
                }
                NavigationLink {
                    DrawingDiscussion(post: post)
                } label: {
                    Label("Discussion", systemImage: "bubble.left")
                }
                .frame(minHeight: 44)
            }
            if let likeError { Text(likeError).font(.footnote).foregroundStyle(Theme.muted) }
            if post.isMine {
                Button("Remove from Community", role: .destructive) { confirmRemoval = true }
                    .disabled(removing)
                    .frame(minHeight: 44)
                if removalFailed {
                    Text("Couldn’t remove the drawing. Try again.").foregroundStyle(Theme.muted)
                }
            }
        }
        .modifier(CardSurface())
        .task(id: post.id) { await loadPhoto() }
        .confirmationDialog("Remove this drawing from Community?", isPresented: $confirmRemoval, titleVisibility: .visible) {
            Button("Remove drawing", role: .destructive) {
                removing = true
                Task {
                    defer { removing = false }
                    do {
                        try await CommunityService.remove(post.id)
                        onRemoved(post.id)
                    } catch {
                        removalFailed = true
                    }
                }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func loadPhoto() async {
        imageFailed = false
        do {
            photo = try await CommunityService.photo(for: post.id)
        } catch {
            if !Task.isCancelled { imageFailed = true }
        }
    }
}

struct DrawingHeart: View {
    let post: CommunityPost
    let busy: Bool
    let action: () -> Void

    var body: some View {
        if post.isMine {
            label
                .accessibilityLabel("\(post.votes) likes")
        } else {
            Button(action: action) { label }
                .buttonStyle(.plain)
                .accessibilityLabel(post.voted ? "Remove like" : "Like drawing")
                .accessibilityValue("\(post.votes) likes")
                .accessibilityAddTraits(post.voted ? .isSelected : [])
                .disabled(busy)
        }
    }

    private var label: some View {
        HStack(spacing: 6) {
            Image(systemName: post.voted ? "heart.fill" : "heart")
                .font(.title3.weight(.semibold))
                .foregroundStyle(post.voted ? Color.red : Theme.ink)
                .accessibilityHidden(true)
            Text(post.votes.formatted())
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
        }
        .padding(.horizontal, 8)
        .frame(minWidth: 44, minHeight: 44)
        .contentShape(Rectangle())
    }
}

struct CommunityShareActions: View {
    let entry: PracticeEntry
    let photo: UIImage?
    @EnvironmentObject private var account: AccountStore

    @State private var postID: UUID?
    @State private var busy = true
    @State private var confirmation: Confirmation?
    @State private var message: String?
    @State private var hidden = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if hidden {
                Text("This drawing was removed by a moderator.")
            } else if let postID {
                Label("Shared to Community", systemImage: "checkmark.circle")
                Button("View in Community") {
                    NotificationCenter.default.post(name: .openCommunity, object: nil)
                }
                .frame(minHeight: 44)
                Button("Remove from Community", role: .destructive) {
                    confirmation = .remove(postID)
                }
                .disabled(busy)
                .frame(minHeight: 44)
            } else if photo != nil {
                Button("Share to Community") {
                    confirmation = .publish
                }
                .buttonStyle(PrimaryButton())
                .disabled(busy)
            }
            if busy { ProgressView() }
            if let message {
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
            }
        }
        .modifier(CardSurface())
        .task(id: account.active?.id) { await loadStatus() }
        .confirmationDialog(
            confirmation?.title ?? "",
            isPresented: Binding(
                get: { confirmation != nil },
                set: { if !$0 { confirmation = nil } }
            ),
            titleVisibility: .visible,
            presenting: confirmation
        ) { action in
            Button(action.buttonTitle, role: action.role) {
                busy = true
                Task { await perform(action) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { action in
            Text(action.message)
        }
    }

    private func loadStatus() async {
        busy = true
        defer { busy = false }
        do {
            let status = try await CommunityService.status(for: entry)
            guard !Task.isCancelled else { return }
            postID = status.postID
            hidden = status.hidden
            message = nil
        } catch {
            if !Task.isCancelled {
                message = "Couldn’t check sharing status. Make sure the Community server is running."
            }
        }
    }

    private func perform(_ action: Confirmation) async {
        defer { busy = false }
        do {
            switch action {
            case .publish:
                guard let photo else { return }
                postID = try await CommunityService.publish(entry, photo: photo)
                message = nil
                NotificationCenter.default.post(name: .communityPostsChanged, object: nil)
            case .remove(let id):
                try await CommunityService.remove(id)
                postID = nil
                message = "Drawing removed from Community."
                NotificationCenter.default.post(name: .communityPostsChanged, object: nil)
            }
        } catch {
            message = "Couldn’t update Community. \(error.localizedDescription)"
        }
    }

    private enum Confirmation {
        case publish
        case remove(UUID)

        var title: String {
            switch self {
            case .publish: "Share this drawing?"
            case .remove: "Remove this drawing from Community?"
            }
        }

        var message: String {
            switch self {
            case .publish: "Ask a grown-up first. Everyone here can see your picture. Show only your drawing, without names or faces."
            case .remove: "Your saved drawing will still be available in Journal."
            }
        }

        var buttonTitle: String {
            switch self {
            case .publish: "Share drawing"
            case .remove: "Remove drawing"
            }
        }

        var role: ButtonRole? {
            if case .remove = self { return .destructive }
            return nil
        }
    }
}
