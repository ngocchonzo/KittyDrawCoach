import SwiftUI

enum Theme {
    static let paper = Color(red: 0.99, green: 0.97, blue: 0.94)
    static let ink = Color(red: 0.18, green: 0.13, blue: 0.23)
    static let accent = Color(red: 0.35, green: 0.22, blue: 0.57)
    static let muted = Color(red: 0.37, green: 0.31, blue: 0.42)
    static let lilac = Color(red: 0.92, green: 0.87, blue: 0.99)
}

struct StudioPage<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) { content }
                .frame(maxWidth: 560)
                .padding(.horizontal, 20)
                .padding(.vertical, 18)
                .frame(maxWidth: .infinity)
        }
        .background(Theme.paper.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
    }
}

struct CardSurface: ViewModifier {
    var color: Color = .white

    func body(content: Content) -> some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(color, in: RoundedRectangle(cornerRadius: 20))
    }
}

struct PrimaryButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 50)
            .padding(.horizontal, 12)
            .background(Theme.accent.opacity(configuration.isPressed ? 0.8 : 1),
                        in: RoundedRectangle(cornerRadius: 15))
            .foregroundStyle(.white)
    }
}

private struct Kitten: View {
    var body: some View {
        Canvas { context, size in
            let unit = min(size.width, size.height) / 100
            let origin = CGPoint(x: (size.width - 100 * unit) / 2, y: (size.height - 100 * unit) / 2)
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: origin.x + x * unit, y: origin.y + y * unit)
            }
            func ellipse(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Path {
                Path(ellipseIn: CGRect(origin: point(x, y), size: CGSize(width: w * unit, height: h * unit)))
            }
            let outline = Color(red: 0.34, green: 0.20, blue: 0.32)
            let peach = Color(red: 1, green: 0.80, blue: 0.61)
            let pink = Color(red: 0.97, green: 0.53, blue: 0.57)
            let head = Path { path in
                path.move(to: point(14, 52))
                path.addQuadCurve(to: point(16, 13), control: point(10, 24))
                path.addQuadCurve(to: point(40, 34), control: point(22, 10))
                path.addQuadCurve(to: point(63, 34), control: point(52, 30))
                path.addQuadCurve(to: point(86, 13), control: point(82, 9))
                path.addQuadCurve(to: point(88, 53), control: point(94, 19))
                path.addCurve(to: point(14, 52), control1: point(108, 98), control2: point(-8, 100))
                path.closeSubpath()
            }
            context.fill(head, with: .color(peach))
            context.stroke(head, with: .color(outline), style: StrokeStyle(lineWidth: 2.7 * unit, lineCap: .round))
            for x in [28.0, 63.0] as [CGFloat] {
                context.fill(ellipse(x, 51, 8, 11), with: .color(outline))
                context.fill(ellipse(x - 2, 65, 12, 6), with: .color(pink.opacity(0.73)))
            }
            context.fill(ellipse(46, 60, 10, 6), with: .color(outline))
            let mouth = Path { path in
                path.move(to: point(51, 65))
                path.addQuadCurve(to: point(42, 69), control: point(50, 74))
                path.move(to: point(51, 65))
                path.addQuadCurve(to: point(60, 69), control: point(53, 74))
            }
            context.stroke(mouth, with: .color(outline), style: StrokeStyle(lineWidth: 2 * unit, lineCap: .round))
        }
        .accessibilityHidden(true)
    }
}

struct RootView: View {
    @AppStorage("experience") private var experience = Experience.firstTime
    @State private var showSettings = false
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack {
                StudioPage {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .center, spacing: 8) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("KittyDraw Coach")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Theme.accent)
                                Text("Draw with Miu")
                                    .font(.largeTitle.bold().width(.condensed))
                                    .accessibilityAddTraits(.isHeader)
                            }
                            Spacer(minLength: 0)
                            Kitten()
                                .frame(width: 100, height: 100)
                                .background(.white.opacity(0.55), in: Circle())
                        }
                        Text("Grab a pencil and paper. Let’s draw!")
                            .foregroundStyle(Theme.muted)
                        Button("Browse lessons") { tab = 1 }
                            .buttonStyle(PrimaryButton())
                    }
                    .modifier(CardSurface(color: Theme.lilac))
                    Text("What shall we draw?")
                        .font(.title2.bold())
                        .accessibilityAddTraits(.isHeader)
                    ForEach(DrawingSkill.topics) { skill in
                        NavigationLink {
                            SkillView(skill: skill)
                        } label: {
                            SkillRow(skill: skill)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .navigationTitle("Home")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showSettings = true } label: {
                            Image(systemName: "gearshape")
                        }
                        .accessibilityLabel("Change experience level")
                    }
                }
            }
            .tabItem { Label("Home", systemImage: "house") }
            .tag(0)

            NavigationStack { PracticeCatalog() }
                .tabItem { Label("Practice", systemImage: "pencil.and.outline") }
                .tag(1)

            NavigationStack { JournalView() }
                .tabItem { Label("Journal", systemImage: "book.closed") }
                .tag(2)

            NavigationStack { CommunityView(isActive: tab == 3) }
                .tabItem { Label("Community", systemImage: "person.2") }
                .tag(3)
        }
        .onReceive(NotificationCenter.default.publisher(for: .openCommunity)) { _ in tab = 3 }
        .sheet(isPresented: $showSettings) {
            LevelSheet(experience: $experience) { showSettings = false }
        }
        .modifier(FirstVisit(experience: $experience))
    }
}

private struct FirstVisit: ViewModifier {
    @Binding var experience: Experience
    @AppStorage("hasSelectedExperience") private var hasSelectedExperience = false

    func body(content: Content) -> some View {
        content.fullScreenCover(isPresented: Binding(
            get: { !hasSelectedExperience },
            set: { if !$0 { hasSelectedExperience = true } }
        )) {
            LevelSheet(experience: $experience) { hasSelectedExperience = true }
                .interactiveDismissDisabled()
        }
    }
}

private struct LevelSheet: View {
    @Binding var experience: Experience
    var onDone: () -> Void

    var body: some View {
        StudioPage {
            Kitten()
                .frame(width: 100, height: 100)
                .background(Theme.lilac, in: Circle())
            Text("Hi, I’m Miu!")
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
            Text("Have you drawn before? I’ll help you pick a picture.")
                .foregroundStyle(Theme.muted)
            ForEach(Experience.allCases) { level in
                Button {
                    experience = level
                } label: {
                    HStack {
                        Text(level.name).font(.headline)
                        Spacer()
                        Image(systemName: level == experience ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(Theme.accent)
                            .accessibilityHidden(true)
                    }
                    .modifier(CardSurface(color: level == experience ? Theme.lilac : .white))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(level == experience ? .isSelected : [])
            }
            Button("Continue", action: onDone)
                .buttonStyle(PrimaryButton())
        }
    }
}

struct PracticeCatalog: View {
    var body: some View {
        StudioPage {
            Text("Pick a picture to draw.")
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
            ForEach(DrawingSkill.topics) { skill in
                NavigationLink {
                    SkillView(skill: skill)
                } label: {
                    SkillRow(skill: skill)
                }
                .buttonStyle(.plain)
            }
        }
        .navigationTitle("Practice")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct SkillRow: View {
    let skill: DrawingSkill

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: skill.icon)
                .font(.title2)
                .frame(width: 49, height: 49)
                .background(skill.color, in: RoundedRectangle(cornerRadius: 13))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(skill.name).font(.headline)
                Text("\(skill.lessons.count) pictures · \(skill.lessons.first?.title ?? "")").font(.subheadline).foregroundStyle(Theme.muted)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.footnote.bold())
                .foregroundStyle(Theme.muted)
                .accessibilityHidden(true)
        }
        .modifier(CardSurface())
    }
}

struct SkillView: View {
    @EnvironmentObject private var store: PracticeStore
    @AppStorage("experience") private var experience = Experience.firstTime
    let skill: DrawingSkill

    var body: some View {
        StudioPage {
            if let lesson = store.recommendation(for: skill, experience: experience) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Recommended by Miu").font(.subheadline.weight(.semibold))
                    Text(lesson.title).font(.title2.bold())
                    NavigationLink {
                        LessonView(lesson: lesson)
                    } label: {
                        Text("Start lesson")
                    }
                    .buttonStyle(PrimaryButton())
                }
                .modifier(CardSurface(color: skill.color))
            }
            Text("All lessons").font(.title3.bold())
            ForEach(skill.lessons) { lesson in
                NavigationLink {
                    LessonView(lesson: lesson)
                } label: {
                    HStack {
                        DrawingGuide(lesson: lesson, preview: true)
                            .frame(width: 72, height: 54)
                            .background(skill.color, in: RoundedRectangle(cornerRadius: 12))
                        VStack(alignment: .leading, spacing: 5) {
                            Text(lesson.title).font(.headline)
                            Label("\(lesson.minutes) min", systemImage: "clock")
                                .font(.subheadline).foregroundStyle(Theme.muted)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote.bold())
                            .accessibilityHidden(true)
                    }
                    .modifier(CardSurface())
                }
                .buttonStyle(.plain)
            }
        }
        .navigationTitle(skill.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
