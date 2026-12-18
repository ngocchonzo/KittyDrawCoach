import SwiftUI
import UIKit

struct DrawingFeedback: Codable {
    let observation: String
    let nextStep: String
    let focus: Focus?
    let isSample: Bool

    struct Focus: Codable {
        let x: CGFloat
        let y: CGFloat
        let width: CGFloat
        let height: CGFloat

        var isValid: Bool {
            x >= 0 && y >= 0 && width >= 0.05 && height >= 0.05
                && x + width <= 1 && y + height <= 1
        }
    }
}

enum DrawingFeedbackService {
    static var endpoint: URL? {
        if let value = Bundle.main.object(forInfoDictionaryKey: "FeedbackEndpoint") as? String,
           let url = URL(string: value), url.scheme == "https", url.host != nil {
            return url
        }
        #if DEBUG && targetEnvironment(simulator)
        return URL(string: "http://localhost:8787/feedback")
        #else
        return nil
        #endif
    }

    static func review(_ photo: UIImage, lesson: Lesson) async throws -> DrawingFeedback {
        guard let endpoint, let jpeg = photo.jpegData(compressionQuality: 0.75) else {
            throw FeedbackError.unavailable
        }
        var request = URLRequest(url: endpoint, timeoutInterval: 40)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(Submission(
            title: lesson.title, checkpoint: lesson.checkpoint, photo: jpeg
        ))
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw FeedbackError.unavailable
        }
        return try JSONDecoder().decode(DrawingFeedback.self, from: data)
    }

    private struct Submission: Encodable {
        let title: String
        let checkpoint: String
        let photo: Data
    }

    private enum FeedbackError: Error {
        case unavailable
    }
}

struct FeedbackNotes: View {
    let feedback: DrawingFeedback

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(feedback.isSample ? "Sample feedback" : "AI feedback", systemImage: "sparkles")
                .font(.headline)
            if feedback.isSample {
                Text("This preview shows an example response.")
                    .foregroundStyle(Theme.muted)
            }
            Text(feedback.observation)
            Text("What to try next").font(.subheadline.bold())
            Text(feedback.nextStep)
        }
    }
}
