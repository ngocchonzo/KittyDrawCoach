import SwiftUI

struct DrawingDiscussion: View {
    @EnvironmentObject private var account: AccountStore
    @State private var post: CommunityPost
    @State private var comments: [DrawingComment] = []
    @State private var draft = ""
    @State private var draftID = UUID()
    @State private var loading = true
    @State private var busy = false
    @State private var message: String?
    @State private var reportTarget: ReportTarget?
    @State private var commentToRemove: DrawingComment?
    @State private var loadID: UUID?
    @FocusState private var editingComment: Bool

    init(post: CommunityPost) {
        _post = State(initialValue: post)
    }

    var body: some View {
        StudioPage {
            VStack(alignment: .leading, spacing: 12) {
                Text(Lesson.find(post.lessonID)?.title ?? "Drawing practice").font(.title2.bold())
                HStack {
                    DrawingHeart(post: post, busy: busy) {
                        run {
                            post = try await CommunityService.toggleLike(for: post)
                            NotificationCenter.default.post(name: .communityPostsChanged, object: nil)
                        }
                    }
                    Spacer()
                    if !post.isMine {
                        Button("Report drawing") { reportTarget = ReportTarget(id: post.id, isComment: false) }
                            .frame(minHeight: 44)
                            .disabled(busy)
                    }
                }
            }
            .modifier(CardSurface())

            Text("Comments").font(.title2.bold())
            composer
            if let message {
                Text(message).foregroundStyle(Theme.muted).modifier(CardSurface())
            }
            if loading {
                ProgressView("Loading comments…")
            } else if comments.isEmpty {
                Text("No comments yet.").foregroundStyle(Theme.muted)
            }
            ForEach(comments) { comment in
                commentCard(comment)
            }
        }
        .navigationTitle("Discussion")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { editingComment = false }
            }
        }
        .refreshable { await load() }
        .task(id: account.active?.id) { await load() }
        .confirmationDialog("Report this content?", isPresented: $reportTarget.isPresent, presenting: reportTarget) { target in
            ForEach(DrawingReportReason.allCases) { reason in
                Button(reason.title) {
                    run {
                        try await CommunityService.report(id: target.id, isComment: target.isComment, reason: reason)
                        message = "Report sent for review."
                    }
                }
            }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Remove your comment?", isPresented: $commentToRemove.isPresent, presenting: commentToRemove) { comment in
            Button("Remove comment", role: .destructive) {
                run {
                    try await CommunityService.removeComment(comment.id)
                    comments.removeAll { $0.id == comment.id }
                }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("Leave drawing feedback", text: $draft, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(2...4)
                .focused($editingComment)
                .onChange(of: draft) { _, _ in draftID = UUID() }
            Text("\(draft.unicodeScalars.count)/280").font(.caption).foregroundStyle(Theme.muted)
            Button("Post comment") {
                editingComment = false
                let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                let id = draftID
                run {
                    let result = try await CommunityService.comment(text, id: id, on: post.id)
                    loadID = nil
                    loading = false
                    comments = result
                    draft = ""
                }
            }
            .buttonStyle(PrimaryButton())
            .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || draft.unicodeScalars.count > 280)
        }
        .disabled(busy)
        .modifier(CardSurface())
    }

    private func commentCard(_ comment: DrawingComment) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(comment.isMine ? "You" : "Community member").font(.subheadline.bold())
            Text(comment.body)
            if comment.isMine {
                Button("Remove comment", role: .destructive) { commentToRemove = comment }
                    .frame(minHeight: 44)
            } else {
                Button("Report comment") { reportTarget = ReportTarget(id: comment.id, isComment: true) }
                    .frame(minHeight: 44)
            }
        }
        .disabled(busy)
        .modifier(CardSurface())
    }

    private func load() async {
        let id = UUID()
        loadID = id
        loading = true
        defer { if loadID == id { loading = false } }
        do {
            let result = try await CommunityService.comments(for: post.id)
            if !Task.isCancelled, loadID == id { comments = result; message = nil }
        } catch {
            if !Task.isCancelled, loadID == id { message = "Couldn’t load comments. Pull down to try again." }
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

    private struct ReportTarget {
        let id: UUID
        let isComment: Bool
    }
}

private extension Optional {
    var isPresent: Bool {
        get { self != nil }
        set { if !newValue { self = nil } }
    }
}
