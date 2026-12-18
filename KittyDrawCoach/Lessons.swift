import SwiftUI

enum DrawingSkill: String, Codable, CaseIterable, Identifiable {
    case shapes, home, nature, animals, scenes, archive

    static let topics: [Self] = [.shapes, .home, .nature, .animals, .scenes]

    var id: Self { self }

    var name: String {
        switch self {
        case .shapes: "Shapes"
        case .home: "At home"
        case .nature: "Outdoors"
        case .animals: "Animals"
        case .scenes: "Picture stories"
        case .archive: "Earlier drawings"
        }
    }

    var icon: String {
        switch self {
        case .shapes: "circle.square"
        case .home: "house"
        case .nature: "leaf"
        case .animals: "pawprint"
        case .scenes: "photo.on.rectangle"
        case .archive: "book"
        }
    }

    var color: Color {
        switch self {
        case .shapes: Color(red: 0.91, green: 0.85, blue: 0.99)
        case .home: Color(red: 0.99, green: 0.87, blue: 0.74)
        case .nature: Color(red: 0.82, green: 0.93, blue: 0.85)
        case .scenes: Color(red: 0.81, green: 0.91, blue: 1)
        case .animals, .archive: Color(red: 0.99, green: 0.89, blue: 0.90)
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

    var ideas: [String] {
        switch id {
        case "rocket": ["Draw a planet with rings.", "Put a passenger in the window."]
        case "robot": ["Invent a button for making rainbows.", "Give your robot a tool for gardening."]
        case "cake": ["Decorate it with your favorite fruit.", "Make a pattern with dots and stripes."]
        case "clock": ["Turn your clock into an animal.", "Show the time you like to play."]
        case "mushroom": ["Add a tiny door for a mouse.", "Draw a family of smaller mushrooms."]
        case "hills": ["Draw a winding path through the valley.", "Make it nighttime with a moon and stars."]
        case "butterfly": ["Repeat the same dots on both wings.", "Give each side a different pattern."]
        case "turtle": ["Fill each patch with a different texture.", "Draw a trail of tiny footprints."]
        case "garden": ["Show where the butterfly flew with dots.", "Add another animal hiding in the garden."]
        case "village": ["Connect the houses with a curvy road.", "Draw a playground for the neighbors."]
        case "ocean": ["Grow seaweed along the bottom.", "Hide a treasure chest on the sea floor."]
        case "space": ["Invent a new flag for the moon.", "Draw a friendly visitor from space."]
        case "sun": ["Show a sleepy sunrise.", "Add a cloud wearing glasses."]
        case "kite": ["Invent a pattern for each triangle.", "Draw who is flying the kite."]
        case "house": ["Draw a guest at the door.", "Make the house float on water."]
        case "lamp": ["Design a striped lampshade.", "Draw what the lamp lights up."]
        case "tree": ["Hide a bird in the branches.", "Show a windy day."]
        case "flower": ["Draw a bee coming to visit.", "Add drops of rain."]
        case "cat": ["Show Miu feeling surprised.", "Give Miu a party hat."]
        case "fish": ["Give the fish a silly hat.", "Invent a pattern of scales."]
        default: []
        }
    }

    static let catalog: [Lesson] = [
        Lesson(id: "sun", skill: .shapes, title: "A sunny circle", minutes: 3,
               steps: ["Draw a big circle.", "Draw short lines all around it.", "Add two eyes and a smile."],
               checkpoint: "Does your sun have rays?", retryTip: "Add a ray in each empty gap."),
        Lesson(id: "kite", skill: .shapes, title: "A diamond kite", minutes: 4,
               steps: ["Draw a diamond with a long bottom tip.", "Draw a cross from tip to tip.", "Add a wavy tail and a bow."],
               checkpoint: "Can you find four triangles?", retryTip: "Join the top and bottom tips first."),
        Lesson(id: "house", skill: .home, title: "My little house", minutes: 4,
               steps: ["Draw a square for the walls.", "Put a triangle roof on top.", "Add a tall door and a small window."],
               checkpoint: "Does the roof touch both top corners?", retryTip: "Draw a line from each corner to the roof tip."),
        Lesson(id: "lamp", skill: .home, title: "A cozy lamp", minutes: 4,
               steps: ["Draw a short line above a longer one.", "Join the ends to make a lampshade.", "Add a stand and a flat oval base."],
               checkpoint: "Is the stand under the middle?", retryTip: "Start halfway along the longer line."),
        Lesson(id: "tree", skill: .nature, title: "A leafy tree", minutes: 4,
               steps: ["Draw a tall box for the trunk.", "Draw a big circle on top.", "Add three little apples."],
               checkpoint: "Do the leaves touch the trunk?", retryTip: "Start your circle at the top of the trunk."),
        Lesson(id: "flower", skill: .nature, title: "A garden flower", minutes: 5,
               steps: ["Draw a little circle near the top.", "Add six oval petals around it.", "Draw a long stem and two leaves."],
               checkpoint: "Do your petals touch the center?", retryTip: "Start each petal at the little circle."),
        Lesson(id: "fish", skill: .animals, title: "A tiny fish", minutes: 4,
               steps: ["Draw an oval on its side.", "Add a triangle tail on the right.", "Draw one eye and a little fin."],
               checkpoint: "Does the tail touch the body?", retryTip: "Start the tail at the end of the oval."),
        Lesson(id: "cat", skill: .animals, title: "Miu the kitten", minutes: 5,
               steps: ["Draw a wide oval for Miu’s face.", "Add two triangle ears on top.", "Add eyes, a nose and whiskers."],
               checkpoint: "Are there whiskers on both cheeks?", retryTip: "Draw two lines out from each cheek."),
        Lesson(id: "rocket", skill: .shapes, title: "Blast off!", minutes: 5,
               steps: ["Draw a tall box with a triangle nose.", "Give it two fins and a round window.", "Draw a flame under the rocket."],
               checkpoint: "Where is your rocket going?", retryTip: "Try a zigzag for the flame."),
        Lesson(id: "robot", skill: .shapes, title: "My helper robot", minutes: 6,
               steps: ["Stack a square head above a box body.", "Add two eyes and an antenna.", "Draw arms and feet."],
               checkpoint: "What can your robot do?", retryTip: "Give each arm a different tool."),
        Lesson(id: "cake", skill: .home, title: "Birthday cake", minutes: 5,
               steps: ["Draw a wide box for the cake.", "Make a wavy line for icing.", "Put two candles on top."],
               checkpoint: "Who is the cake for?", retryTip: "Try repeating little waves across the top."),
        Lesson(id: "clock", skill: .home, title: "A funny clock", minutes: 6,
               steps: ["Find a clock. Draw its round face.", "Make four marks around the edge.", "Draw one long hand and one short hand."],
               checkpoint: "Do the hands meet in the middle?", retryTip: "Start both hands at the same dot."),
        Lesson(id: "mushroom", skill: .nature, title: "A tiny mushroom", minutes: 5,
               steps: ["Draw a short stem with a flat bottom.", "Put a big curved cap on top.", "Add spots of different sizes."],
               checkpoint: "Is the cap wider than the stem?", retryTip: "Let the cap stick out on both sides."),
        Lesson(id: "hills", skill: .nature, title: "Mountain morning", minutes: 6,
               steps: ["Draw a tall peak and a smaller one.", "Add zigzags for snow.", "Draw the sun above the valley."],
               checkpoint: "Which mountain is farther away?", retryTip: "Make the far mountain smaller."),
        Lesson(id: "butterfly", skill: .animals, title: "Mirror wings", minutes: 6,
               steps: ["Draw a thin oval and two feelers.", "Draw two wings on the left.", "Copy both wings on the right."],
               checkpoint: "Can you match the wings in pairs?", retryTip: "Compare the top tips on both sides."),
        Lesson(id: "turtle", skill: .animals, title: "A slow turtle", minutes: 6,
               steps: ["Draw a low dome with a flat bottom.", "Add a head, an eye and two feet.", "Divide the shell into patches."],
               checkpoint: "What shapes are on the shell?", retryTip: "Try a zigzag across the shell."),
        Lesson(id: "garden", skill: .scenes, title: "Miu in the garden", minutes: 8,
               steps: ["Draw Miu near the bottom of the page.", "Plant a flower on each side.", "Add a butterfly above Miu."],
               checkpoint: "What caught Miu’s eye?", retryTip: "Leave a space above the ears."),
        Lesson(id: "village", skill: .scenes, title: "My neighborhood", minutes: 9,
               steps: ["Draw a large house on the left.", "Add a smaller house farther away.", "Plant a tree between them."],
               checkpoint: "Which house looks closer?", retryTip: "Put the closer house lower on the page."),
        Lesson(id: "ocean", skill: .scenes, title: "Under the sea", minutes: 8,
               steps: ["Draw a big fish on the left.", "Add two little fish on the right.", "Make bubbles above the big fish."],
               checkpoint: "Can you spot three sizes of fish?", retryTip: "Leave some space between the fish."),
        Lesson(id: "space", skill: .scenes, title: "Robot on the moon", minutes: 9,
               steps: ["Draw a robot on the left.", "Park a rocket on the right.", "Add a moon surface and craters."],
               checkpoint: "What did your robot discover?", retryTip: "Draw flat ovals for craters.")
    ]

    // Keep original IDs and self-checks for saved drawings and shared posts.
    private static let archive: [Lesson] = [
        Lesson(id: "shape-1", skill: .archive, title: "Turn a square into a cube", minutes: 5,
               steps: ["Lightly sketch a square in the middle of your paper.",
                       "Draw a square of the same size slightly above and to the right of the first one.",
                       "Connect the matching corners, then darken the visible edges."],
               checkpoint: "Are the edges that recede into the page roughly parallel?",
               retryTip: "Draw the three visible receding edges in the same direction and at the same length before finishing the back edges."),
        Lesson(id: "shape-2", skill: .archive, title: "Draw a cylinder", minutes: 8,
               steps: ["Draw a horizontal ellipse for the top of the cylinder.",
                       "Draw a line down from each end of the ellipse. Keep the two lines roughly parallel.",
                       "Add an ellipse at the base, then darken its lower half."],
               checkpoint: "Do the centers of both ellipses line up vertically?",
               retryTip: "Sketch a light vertical guideline before drawing the ellipses."),
        Lesson(id: "proportion-1", skill: .archive, title: "Compare a square and a rectangle", minutes: 5,
               steps: ["Draw a square to use as a unit of measurement.",
                       "Draw a rectangle as tall as the square and twice as wide.",
                       "Use your pencil to compare the widths, then adjust your sketch."],
               checkpoint: "Is the rectangle about twice as wide as the square?",
               retryTip: "Place both shapes on the same horizontal line to make them easier to compare."),
        Lesson(id: "proportion-2", skill: .archive, title: "Sketch a mug", minutes: 8,
               steps: ["Look at a mug and compare its height to its width.",
                       "Sketch a rectangle with the proportions you estimated.",
                       "Use the rectangle as a guide for the rim, body, and handle."],
               checkpoint: "Does the height-to-width ratio of the mug’s body match the mug you’re drawing?",
               retryTip: "Use your pencil to measure the width of the mug’s body, then estimate its height in those units."),
        Lesson(id: "perspective-1", skill: .archive, title: "Draw a road in one-point perspective", minutes: 6,
               steps: ["Draw a horizon line and mark a vanishing point on it.",
                       "Draw a line from each bottom corner of the page to the vanishing point.",
                       "Add lane markings that get smaller as they approach the horizon."],
               checkpoint: "Do both edges of the road lead to the same vanishing point?",
               retryTip: "Keep the vanishing point fixed and use a ruler to check both edges of the road."),
        Lesson(id: "perspective-2", skill: .archive, title: "Draw a box in perspective", minutes: 10,
               steps: ["Draw a horizon line, add a vanishing point on it, and sketch a rectangle below the line.",
                       "Draw light guidelines from the four corners of the rectangle toward the vanishing point.",
                       "Choose how deep the box should be, then draw the horizontal and vertical edges of its back face."],
               checkpoint: "Do the receding edges all point to the same vanishing point?",
               retryTip: "Extend the receding edges with light pencil lines to see whether they meet."),
        Lesson(id: "shading-1", skill: .archive, title: "Make a three-value scale", minutes: 5,
               steps: ["Draw three boxes of the same size side by side.",
                       "Keep the first box light, shade the middle box, and make the last box the darkest.",
                       "Look at the boxes from a distance and adjust the shading until all three values are distinct."],
               checkpoint: "Can you tell the light, middle, and dark values apart from a distance?",
               retryTip: "Start with a light layer of pencil shading and build it up gradually."),
        Lesson(id: "shading-2", skill: .archive, title: "Shade a sphere", minutes: 10,
               steps: ["Draw a circle and mark the light source at the upper left.",
                       "Keep the side facing the light pale and gradually darken it toward the lower right.",
                       "Add a cast shadow next to the base, extending away from the light source."],
               checkpoint: "Are the darkest area and the cast shadow on the side away from the light?",
               retryTip: "Draw an arrow outside the sphere to show where the light comes from. Use it as a guide while shading.")
    ]

    static func find(_ id: String) -> Lesson? { catalog.first { $0.id == id } ?? archive.first { $0.id == id } }
}

// Each layer adds only the marks described in the matching instruction.
struct DrawingGuide: View {
    let lesson: Lesson
    var step = 2
    var preview = false

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / 160, size.height / 120)
            context.translateBy(x: (size.width - 160 * scale) / 2, y: (size.height - 120 * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            for (index, path) in layers.enumerated() where index <= step {
                let ink = !preview && index == step ? Theme.accent : Theme.ink
                context.stroke(path, with: .color(ink), style: StrokeStyle(
                    lineWidth: preview ? 4.5 : 2.6, lineCap: .round, lineJoin: .round))
            }
        }
        .aspectRatio(4.0 / 3.0, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private var layers: [Path] { marks(for: lesson.id) }

    private func picture(_ id: String, _ x: CGFloat, _ y: CGFloat, _ scale: CGFloat) -> Path {
        let transform = CGAffineTransform(translationX: x, y: y)
            .scaledBy(x: scale, y: scale).translatedBy(x: -80, y: -60)
        var result = Path()
        for path in marks(for: id) { result.addPath(path, transform: transform) }
        return result
    }

    private func marks(for id: String) -> [Path] {
        var a = Path(), b = Path(), c = Path()
        func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x: x - w/2, y: y - h/2, width: w, height: h))
        }
        func line(_ points: CGFloat...) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: points[0], y: points[1]))
            for i in stride(from: 2, to: points.count, by: 2) {
                path.addLine(to: CGPoint(x: points[i], y: points[i+1]))
            }
            return path
        }
        switch id {
        case "sun":
            a = oval(80,60,66,66)
            for n in 0..<12 {
                let angle = CGFloat(n) * .pi / 6
                let x = cos(angle), y = sin(angle)
                b.addPath(line(80+39*x,60+39*y,80+51*x,60+51*y))
            }
            for x: CGFloat in [68,92] { c.addPath(oval(x,53,3,5)) }
            c.move(to: CGPoint(x: 68, y: 67))
            c.addQuadCurve(to: CGPoint(x: 92, y: 67), control: CGPoint(x: 80, y: 82))
        case "kite":
            a = line(75,8,112,36,75,85,38,36,75,8)
            b = line(75,8,75,85)
            b.addPath(line(38,36,112,36))
            c.move(to: CGPoint(x: 75, y: 85))
            c.addCurve(to: CGPoint(x: 116, y: 110), control1: CGPoint(x: 73, y: 115), control2: CGPoint(x: 110, y: 85))
            c.addPath(line(86,90,104,104,104,90,86,104,86,90))
        case "house":
            a.addRect(CGRect(x: 48,y: 44,width: 64,height: 64))
            b = line(48,44,80,11,112,44)
            c = line(58,108,58,73,76,73,76,108)
            c.addRect(CGRect(x: 86,y: 58,width: 16,height: 16))
        case "lamp":
            a = line(60,15,100,15)
            a.addPath(line(40,62,120,62))
            b = line(60,15,40,62)
            b.addPath(line(100,15,120,62))
            c = line(80,62,80,96)
            c.addPath(oval(80,102,54,12))
        case "tree":
            a.addRect(CGRect(x: 70,y: 75,width: 20,height: 34))
            b = oval(80,42,66,66)
            c = oval(65,37,10,10)
            c.addPath(oval(94,31,10,10))
            c.addPath(oval(84,55,10,10))
        case "flower":
            a = oval(80,40,18,18)
            for n in 0..<6 {
                let angle = CGFloat(n) * .pi / 3
                b.addPath(oval(0,-20,17,22), transform: CGAffineTransform(translationX: 80,y: 40).rotated(by: angle))
            }
            c = line(80,71,80,110)
            c.addPath(oval(68,87,24,11))
            c.addPath(oval(92,97,24,11))
        case "fish":
            a = oval(66,60,90,56)
            b = line(111,60,139,36,139,84,111,60)
            c = oval(42,54,7,7)
            c.addPath(line(65,60,84,51,84,69,65,60))
        case "cat":
            a = oval(80,68,96,74)
            b = line(37,51,39,13,65,33)
            b.addPath(line(95,33,121,13,123,51))
            for x: CGFloat in [61,99] { c.addPath(oval(x,63,5,7)) }
            c.addPath(line(74,74,86,74,80,80,74,74))
            c.addPath(line(51,75,15,70))
            c.addPath(line(51,81,18,90))
            c.addPath(line(109,75,145,70))
            c.addPath(line(109,81,142,90))
        case "rocket":
            a = line(63,79,63,32,80,8,97,32,97,79,63,79)
            a.addPath(line(63,32,97,32))
            b = oval(80,49,18,18)
            b.addPath(line(63,57,46,83,63,77))
            b.addPath(line(97,57,114,83,97,77))
            c = line(68,79,70,99,76,93,80,112,86,93,91,99,92,79)
        case "robot":
            a.addRect(CGRect(x:59,y:21,width:42,height:42))
            a.addRect(CGRect(x:53,y:63,width:54,height:35))
            b = line(80,21,80,12)
            b.addPath(oval(80,9,6,6))
            for x: CGFloat in [70,90] {
                b.addPath(oval(x,41,6,6))
                c.addRect(CGRect(x:x-7,y:98,width:14,height:10))
            }
            c.addPath(line(53,74,38,74,30,59))
            c.addPath(line(107,74,122,74,130,59))
        case "cake":
            a.addRect(CGRect(x:26,y:49,width:108,height:48))
            b.move(to: CGPoint(x:26,y:65))
            for x in stride(from: 26, to: 134, by: 18) {
                b.addQuadCurve(to: CGPoint(x:x+18,y:65), control: CGPoint(x:x+9,y:x % 36 == 26 ? 79 : 51))
            }
            for x: CGFloat in [60,100] {
                c.addRect(CGRect(x:x-4,y:29,width:8,height:20))
                c.addPath(oval(x,21,7,12))
            }
        case "clock":
            a = oval(80,60,94,94)
            b = line(80,19,80,26)
            b.addPath(line(80,94,80,101))
            b.addPath(line(39,60,46,60))
            b.addPath(line(114,60,121,60))
            c = line(64,45,80,60,108,42)
        case "mushroom":
            a = line(68,63,62,104,98,104,92,63)
            b = line(23,63,137,63)
            b.addCurve(to: CGPoint(x:23,y:63), control1: CGPoint(x:121,y:-4), control2: CGPoint(x:39,y:-4))
            c = oval(55,45,13,13)
            c.addPath(oval(82,33,20,20))
            c.addPath(oval(108,48,9,9))
        case "hills":
            a = line(7,98,58,14,109,98)
            a.addPath(line(92,70,116,38,153,98))
            b = line(39,45,51,40,58,49,66,39,77,45)
            b.addPath(line(103,55,115,59,122,52,128,57))
            c = oval(94,24,24,24)
        case "butterfly":
            a = oval(80,65,12,68)
            a.addPath(line(67,12,80,31,93,12))
            b.move(to: CGPoint(x:74,y:51))
            b.addCurve(to: CGPoint(x:74,y:68),control1: CGPoint(x:9,y:-28),control2: CGPoint(x:2,y:74))
            b.addCurve(to: CGPoint(x:75,y:85),control1: CGPoint(x:5,y:67),control2: CGPoint(x:47,y:139))
            c = b.applying(CGAffineTransform(a:-1,b:0,c:0,d:1,tx:160,ty:0))
        case "turtle":
            a = line(21,76,115,76)
            a.addQuadCurve(to: CGPoint(x:21,y:76),control: CGPoint(x:68,y:-21))
            b = oval(130,65,32,28)
            b.addPath(oval(136,61,3,3))
            for x: CGFloat in [35,86] { b.addPath(line(x,76,x-4,91,x+13,91,x+14,76)) }
            c = line(29,61,47,54,68,68,89,54,107,61)
            c.addPath(line(47,54,52,34))
            c.addPath(line(89,54,84,34))
        case "garden":
            a = picture("cat", 80, 79, 0.56)
            b = picture("flower", 23, 76, 0.68)
            b.addPath(picture("flower", 137, 80, 0.59))
            c = picture("butterfly", 92, 25, 0.38)
        case "village":
            a = picture("house", 42, 70, 0.88)
            b = picture("house", 132, 39, 0.56)
            c = picture("tree", 95, 61, 0.5)
        case "ocean":
            a = picture("fish", 50, 73, 0.73)
            b = picture("fish", 120, 34, 0.48)
            b.addPath(picture("fish", 129, 78, 0.35))
            c = oval(17,45,8,8)
            c.addPath(oval(29,32,13,13))
            c.addPath(oval(19,15,6,6))
        case "space":
            a = picture("robot", 43, 51, 0.76)
            b = picture("rocket", 119, 48, 0.78)
            c = line(5,89,155,89)
            c.addPath(oval(42,100,31,9))
            c.addPath(oval(106,108,44,10))
        default: break
        }
        return [a,b,c]
    }
}
