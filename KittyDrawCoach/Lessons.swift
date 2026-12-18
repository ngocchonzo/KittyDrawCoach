import SwiftUI

enum DrawingSkill: String, Codable, CaseIterable, Identifiable {
    case shapes, proportions, perspective, shading

    var id: Self { self }

    var name: String {
        switch self {
        case .shapes: "Shapes"
        case .proportions: "Proportions"
        case .perspective: "Perspective"
        case .shading: "Shading"
        }
    }

    var icon: String {
        switch self {
        case .shapes: "cube"
        case .proportions: "ruler"
        case .perspective: "point.topleft.down.to.point.bottomright.curvepath"
        case .shading: "circle.lefthalf.filled"
        }
    }

    var color: Color {
        switch self {
        case .shapes: Color(red: 0.91, green: 0.85, blue: 0.99)
        case .proportions: Color(red: 0.99, green: 0.87, blue: 0.74)
        case .perspective: Color(red: 0.82, green: 0.93, blue: 0.85)
        case .shading: Color(red: 0.99, green: 0.89, blue: 0.90)
        }
    }

    var lessons: [Lesson] { Lesson.catalog.filter { $0.skill == self } }
}

enum Experience: String, CaseIterable, Identifiable {
    // Keep these stored values so existing installations retain their selected level.
    case firstTime = "Mới bắt đầu"
    case somePractice = "Đã từng luyện vẽ"

    var id: Self { self }
    var startingIndex: Int { self == .firstTime ? 0 : 1 }

    var name: String {
        switch self {
        case .firstTime: "New to drawing"
        case .somePractice: "I’ve practiced before"
        }
    }
}

struct Lesson: Identifiable, Hashable {
    let id: String
    let skill: DrawingSkill
    let title: String
    let minutes: Int
    let steps: [String]
    let checkpoint: String
    let retryTip: String

    static let catalog: [Lesson] = [
        Lesson(id: "shape-1", skill: .shapes, title: "Turn a square into a cube", minutes: 5,
               steps: ["Lightly sketch a square in the middle of your paper.",
                       "Draw a square of the same size slightly above and to the right of the first one.",
                       "Connect the matching corners, then darken the visible edges."],
               checkpoint: "Are the edges that recede into the page roughly parallel?",
               retryTip: "Draw the three visible receding edges in the same direction and at the same length before finishing the back edges."),
        Lesson(id: "shape-2", skill: .shapes, title: "Draw a cylinder", minutes: 8,
               steps: ["Draw a horizontal ellipse for the top of the cylinder.",
                       "Draw a line down from each end of the ellipse. Keep the two lines roughly parallel.",
                       "Add an ellipse at the base, then darken its lower half."],
               checkpoint: "Do the centers of both ellipses line up vertically?",
               retryTip: "Sketch a light vertical guideline before drawing the ellipses."),
        Lesson(id: "proportion-1", skill: .proportions, title: "Compare a square and a rectangle", minutes: 5,
               steps: ["Draw a square to use as a unit of measurement.",
                       "Draw a rectangle as tall as the square and twice as wide.",
                       "Use your pencil to compare the widths, then adjust your sketch."],
               checkpoint: "Is the rectangle about twice as wide as the square?",
               retryTip: "Place both shapes on the same horizontal line to make them easier to compare."),
        Lesson(id: "proportion-2", skill: .proportions, title: "Sketch a mug", minutes: 8,
               steps: ["Look at a mug and compare its height to its width.",
                       "Sketch a rectangle with the proportions you estimated.",
                       "Use the rectangle as a guide for the rim, body, and handle."],
               checkpoint: "Does the height-to-width ratio of the mug’s body match the mug you’re drawing?",
               retryTip: "Use your pencil to measure the width of the mug’s body, then estimate its height in those units."),
        Lesson(id: "perspective-1", skill: .perspective, title: "Draw a road in one-point perspective", minutes: 6,
               steps: ["Draw a horizon line and mark a vanishing point on it.",
                       "Draw a line from each bottom corner of the page to the vanishing point.",
                       "Add lane markings that get smaller as they approach the horizon."],
               checkpoint: "Do both edges of the road lead to the same vanishing point?",
               retryTip: "Keep the vanishing point fixed and use a ruler to check both edges of the road."),
        Lesson(id: "perspective-2", skill: .perspective, title: "Draw a box in perspective", minutes: 10,
               steps: ["Draw a horizon line, add a vanishing point on it, and sketch a rectangle below the line.",
                       "Draw light guidelines from the four corners of the rectangle toward the vanishing point.",
                       "Choose how deep the box should be, then draw the horizontal and vertical edges of its back face."],
               checkpoint: "Do the receding edges all point to the same vanishing point?",
               retryTip: "Extend the receding edges with light pencil lines to see whether they meet."),
        Lesson(id: "shading-1", skill: .shading, title: "Make a three-value scale", minutes: 5,
               steps: ["Draw three boxes of the same size side by side.",
                       "Keep the first box light, shade the middle box, and make the last box the darkest.",
                       "Look at the boxes from a distance and adjust the shading until all three values are distinct."],
               checkpoint: "Can you tell the light, middle, and dark values apart from a distance?",
               retryTip: "Start with a light layer of pencil shading and build it up gradually."),
        Lesson(id: "shading-2", skill: .shading, title: "Shade a sphere", minutes: 10,
               steps: ["Draw a circle and mark the light source at the upper left.",
                       "Keep the side facing the light pale and gradually darken it toward the lower right.",
                       "Add a cast shadow next to the base, extending away from the light source."],
               checkpoint: "Are the darkest area and the cast shadow on the side away from the light?",
               retryTip: "Draw an arrow outside the sphere to show where the light comes from. Use it as a guide while shading.")
    ]

    static func find(_ id: String) -> Lesson? { catalog.first { $0.id == id } }
}
