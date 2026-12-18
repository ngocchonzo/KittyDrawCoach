import AVFoundation
import ImageIO
import PhotosUI
import SwiftUI
import UIKit

struct LessonView: View {
    @EnvironmentObject private var store: PracticeStore
    @AppStorage("experience") private var experience = Experience.firstTime
    @State private var step = 0
    @State private var hideGuide = false
    @State private var ideaIndex = 0
    @State private var selection: PhotosPickerItem?
    @State private var photo: UIImage?
    @State private var isLoading = false
    @State private var showCamera = false
    @State private var requestingCamera = false
    @State private var savedEntry: PracticeEntry?
    @State private var message: String?
    @State private var feedback: DrawingFeedback?
    @State private var feedbackRequest: UUID?
    @State private var feedbackError = false
    let lesson: Lesson

    var body: some View {
        StudioPage {
            VStack(alignment: .leading, spacing: 8) {
                Label("\(lesson.minutes) min", systemImage: "clock")
                    .font(.subheadline.weight(.semibold))
                Text(lesson.title)
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
            }
            .modifier(CardSurface(color: lesson.skill.color))

            if step < lesson.steps.count {
                instructions
            } else if let savedEntry {
                ReviewCard(lesson: lesson, entry: savedEntry, photo: photo)
                if CommunityService.endpoint != nil {
                    CommunityShareActions(entry: savedEntry, photo: photo)
                }
                if let next = store.recommendation(for: lesson.skill, experience: experience),
                   next.id != lesson.id {
                    NavigationLink {
                        LessonView(lesson: next)
                    } label: {
                        Text("Next · \(next.title)")
                    }
                    .buttonStyle(PrimaryButton())
                }
                Button("Practice again") {
                    savedEntryReset()
                }
                .frame(minHeight: 44)
            } else {
                submission
            }
        }
        .navigationTitle(lesson.skill.name)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: selection) {
            guard let item = selection else { return }
            resetFeedback()
            isLoading = true
            photo = nil
            defer {
                if selection == item { isLoading = false }
            }
            do {
                guard let data = try await item.loadTransferable(type: Data.self),
                      let image = DrawingPhoto.thumbnail(from: data) else {
                    if !Task.isCancelled { message = "This photo couldn’t be opened. Choose a different one." }
                    return
                }
                guard !Task.isCancelled, selection == item else { return }
                photo = image
            } catch {
                if !Task.isCancelled { message = "The photo couldn’t be loaded. Try selecting it again." }
            }
        }
        .task(id: feedbackRequest) {
            guard let request = feedbackRequest, let photo else { return }
            defer {
                if feedbackRequest == request { feedbackRequest = nil }
            }
            do {
                let result = try await DrawingFeedbackService.review(photo, lesson: lesson)
                guard !Task.isCancelled, feedbackRequest == request else { return }
                feedback = result
            } catch {
                if !Task.isCancelled, feedbackRequest == request { feedbackError = true }
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraView { image in
                selection = nil
                isLoading = false
                resetFeedback()
                photo = DrawingPhoto.cameraImage(image)
            }
            .ignoresSafeArea()
        }
        .alert("KittyDraw Coach", isPresented: Binding(
            get: { message != nil },
            set: { if !$0 { message = nil } }
        )) {
            Button("Close", role: .cancel) { message = nil }
        } message: {
            Text(message ?? "")
        }
    }

    private var instructions: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Step \(step + 1) of \(lesson.steps.count)")
                .font(.headline)
                .foregroundStyle(Theme.accent)
            ProgressView(value: Double(step + 1), total: Double(lesson.steps.count))
                .accessibilityHidden(true)
            if !hideGuide {
                DrawingGuide(lesson: lesson, step: step)
                    .frame(maxWidth: .infinity, maxHeight: 210)
                    .background(lesson.skill.color.opacity(0.32), in: RoundedRectangle(cornerRadius: 18))
            }
            Text(lesson.steps[step])
                .font(.title3)
            Button {
                hideGuide.toggle()
            } label: {
                Label(hideGuide ? "Show me a hint" : "Hide picture and try from memory",
                      systemImage: hideGuide ? "eye" : "eye.slash")
                    .frame(minHeight: 44)
            }
            if step == lesson.steps.count - 1, !lesson.ideas.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Make it yours", systemImage: "sparkles")
                        .font(.headline)
                    Text(lesson.ideas[ideaIndex])
                    Button("Try another idea") {
                        ideaIndex = (ideaIndex + 1) % lesson.ideas.count
                    }
                    .frame(minHeight: 44)
                }
                .modifier(CardSurface(color: lesson.skill.color))
            }
            Button(step == lesson.steps.count - 1 ? "Finish drawing" : "Next step") {
                step += 1
            }
            .buttonStyle(PrimaryButton())
            if step > 0 {
                Button("Previous step") { step -= 1 }
                    .frame(minHeight: 44)
            }
        }
        .modifier(CardSurface())
    }

    private var submission: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Add a photo of your drawing").font(.title2.bold())
            Text("Show just your page. Leave out faces and names.")
                .foregroundStyle(Theme.muted)
            if isLoading { ProgressView("Loading photo…") }
            if let photo {
                DrawingPreview(photo: photo, focus: feedback?.focus)
            }
            PhotosPicker(selection: $selection, matching: .images) {
                Label("Choose from Photos", systemImage: "photo")
                    .frame(minHeight: 44)
            }
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                Button {
                    requestingCamera = true
                    Task { await requestCamera() }
                } label: {
                    Label("Take a photo", systemImage: "camera")
                        .frame(minHeight: 44)
                }
                .disabled(requestingCamera)
            }
            if let photo {
                if let feedback {
                    Divider()
                    FeedbackNotes(feedback: feedback)
                } else if DrawingFeedbackService.endpoint != nil {
                    Divider()
                    Text("Ask a grown-up first. This sends your picture and lesson to the AI coach.")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                    if feedbackRequest != nil {
                        ProgressView("Reviewing drawing…")
                    } else {
                        if feedbackError {
                            Text("Feedback is unavailable right now. Try again or continue with the self-check.")
                                .foregroundStyle(Theme.muted)
                        }
                        Button(feedbackError ? "Retry AI feedback" : "Get AI feedback") {
                            feedbackError = false
                            feedbackRequest = UUID()
                        }
                        .frame(minHeight: 44)
                    }
                }
                Divider()
                Text("My turn to check").font(.headline)
                Text(lesson.checkpoint)
                Button("I did it!") { save(photo, metGoal: true) }
                    .buttonStyle(PrimaryButton())
                Button("I’ll try again") { save(photo, metGoal: false) }
                    .frame(minHeight: 44)
            }
            Button("Review instructions") { step = 0 }
                .frame(minHeight: 44)
        }
        .modifier(CardSurface())
    }

    private func requestCamera() async {
        defer { requestingCamera = false }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            showCamera = true
        case .notDetermined:
            showCamera = await AVCaptureDevice.requestAccess(for: .video)
            if !showCamera { message = "Choose a photo from your library or allow camera access in Settings." }
        case .denied, .restricted:
            message = "Choose a photo from your library or check camera access in Settings."
        @unknown default:
            message = "The camera is unavailable. Choose a photo from your library."
        }
    }

    private func save(_ photo: UIImage, metGoal: Bool) {
        do {
            savedEntry = try store.save(photo: photo, lesson: lesson, metGoal: metGoal, feedback: feedback)
            resetFeedback()
        } catch {
            message = store.storageError ?? "Your practice session couldn’t be saved. Your photo is still here so you can try again."
        }
    }

    private func savedEntryReset() {
        hideGuide = false
        ideaIndex = (ideaIndex + 1) % max(1, lesson.ideas.count)
        savedEntry = nil
        selection = nil
        photo = nil
        step = 0
    }

    private func resetFeedback() {
        feedback = nil
        feedbackRequest = nil
        feedbackError = false
    }
}

struct JournalView: View {
    @EnvironmentObject private var store: PracticeStore

    var body: some View {
        StudioPage {
            Text("Practice journal")
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
            if let error = store.storageError {
                Text(error).modifier(CardSurface())
            } else if store.entries.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Label("No drawings yet", systemImage: "book.closed").font(.headline)
                    Text("Save your first picture to see it here.")
                        .foregroundStyle(Theme.muted)
                }
                .modifier(CardSurface())
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    Text("My drawings").font(.headline)
                    ForEach(DrawingSkill.allCases.filter { skill in skill != .archive || store.entries.contains { Lesson.find($0.lessonID)?.skill == .archive } }) { skill in
                        HStack {
                            Label(skill.name, systemImage: skill.icon)
                            Spacer()
                            Text(store.entries.filter { Lesson.find($0.lessonID)?.skill == skill }.count.formatted())
                                .monospacedDigit()
                        }
                    }
                }
                .modifier(CardSurface(color: Theme.lilac))
                ForEach(store.entries) { entry in
                    if let lesson = Lesson.find(entry.lessonID) {
                        NavigationLink {
                            JournalDetail(entry: entry, lesson: lesson)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(lesson.title).font(.headline)
                                Text(entry.date, format: Date.FormatStyle(date: .abbreviated, time: .shortened)
                                    .locale(Locale(identifier: "en")))
                                    .font(.subheadline).foregroundStyle(Theme.muted)
                                Text(entry.metGoal ? "I did it!" : "I’ll try again")
                                    .font(.subheadline.weight(.medium)).foregroundStyle(Theme.accent)
                            }
                            .modifier(CardSurface())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .navigationTitle("Journal")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if CommunityService.endpoint != nil {
                NavigationLink {
                    AccountView()
                } label: {
                    Label("Account", systemImage: "person.crop.circle")
                }
            }
        }
    }
}

private struct JournalDetail: View {
    @EnvironmentObject private var store: PracticeStore
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false
    @State private var deleteFailed = false
    let entry: PracticeEntry
    let lesson: Lesson

    var body: some View {
        let photo = store.image(entry)
        StudioPage {
            ReviewCard(lesson: lesson, entry: entry, photo: photo)
            if CommunityService.endpoint != nil {
                CommunityShareActions(entry: entry, photo: photo)
            }
            Button("Delete session", role: .destructive) { confirmDelete = true }
                .frame(minHeight: 44)
        }
        .navigationTitle(lesson.title)
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Delete the photo and result for this session?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete session", role: .destructive) {
                do {
                    try store.remove(entry)
                    dismiss()
                } catch {
                    deleteFailed = true
                }
            }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Couldn’t delete the session", isPresented: $deleteFailed) {
            Button("Close", role: .cancel) {}
        }
    }
}

private struct ReviewCard: View {
    let lesson: Lesson
    let entry: PracticeEntry
    let photo: UIImage?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Saved to your journal", systemImage: "checkmark.circle.fill")
                .font(.title2.bold())
            if let photo {
                DrawingPreview(photo: photo, focus: entry.feedback?.focus)
            } else {
                Text("The drawing photo couldn’t be opened. Your self-check result is still available.")
                    .foregroundStyle(Theme.muted)
            }
            Text("My turn to check · \(entry.metGoal ? "I did it!" : "I’ll try again")")
                .font(.headline)
            Text(lesson.checkpoint)
            if entry.metGoal {
                Text("You did it! What will you draw next?")
            } else {
                Text("Tip for next time").font(.headline)
                Text(lesson.retryTip)
            }
            if let feedback = entry.feedback {
                Divider()
                FeedbackNotes(feedback: feedback)
            }
        }
        .modifier(CardSurface())
    }
}

struct DrawingPreview: View {
    let photo: UIImage
    let focus: DrawingFeedback.Focus?
    var label: LocalizedStringKey = "Photo of your drawing"

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(uiImage: photo)
                .resizable()
                .scaledToFit()
                .overlay {
                    if let focus, focus.isValid {
                        GeometryReader { image in
                            RoundedRectangle(cornerRadius: 5)
                                .strokeBorder(Theme.accent, style: StrokeStyle(lineWidth: 3, dash: [6, 3]))
                                .background(.white.opacity(0.25))
                                .frame(width: image.size.width * focus.width, height: image.size.height * focus.height)
                                .offset(x: image.size.width * focus.x, y: image.size.height * focus.y)
                        }
                        .accessibilityHidden(true)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: 340)
                .background(Theme.paper, in: RoundedRectangle(cornerRadius: 12))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .accessibilityLabel(label)
            if focus?.isValid == true {
                Text("Dashed outline shows an approximate area to review.")
                    .font(.caption).foregroundStyle(Theme.muted)
            }
        }
    }
}

private enum DrawingPhoto {
    static func thumbnail(from data: Data) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: 1600
              ] as CFDictionary) else { return nil }
        return UIImage(cgImage: thumbnail)
    }

    @MainActor
    static func cameraImage(_ image: UIImage) -> UIImage {
        let ratio = min(1, 1600 / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * ratio, height: image.size.height * ratio)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}

private struct CameraView: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss
    var onCapture: (UIImage) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let controller = UIImagePickerController()
        controller.sourceType = .camera
        controller.cameraCaptureMode = .photo
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {
        context.coordinator.parent = self
    }

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        var parent: CameraView

        init(parent: CameraView) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.onCapture(image) }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
