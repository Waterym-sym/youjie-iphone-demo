import SwiftUI

extension Color {
    static let vermilion = Color(red: 0.73, green: 0.205, blue: 0.115)
    static let inkAccent = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
          ? UIColor(red: 1, green: 0.54, blue: 0.39, alpha: 1)
          : UIColor(red: 0.70, green: 0.18, blue: 0.09, alpha: 1)
    })
}

struct GlassSurface: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var solid
    var prominent = false
    private var wash: Color { scheme == .dark ? Color(white: 0.15) : .white }
    @ViewBuilder func body(content: Content) -> some View {
        if solid {
            content.background(prominent ? Color.vermilion : wash, in: Capsule())
                .overlay(Capsule().stroke(.primary.opacity(0.2), lineWidth: 1))
        } else if #available(iOS 26, *) {
            content.glassEffect(.regular.tint(prominent ? Color.vermilion.opacity(0.91) : wash.opacity(0.46)).interactive(), in: Capsule())
                .overlay(Capsule().strokeBorder(LinearGradient(colors:[.white.opacity(0.78), .white.opacity(0.08), .white.opacity(0.40)],startPoint:.top,endPoint:.bottom),lineWidth:1.2).allowsHitTesting(false))
                .background(Capsule().fill(prominent ? Color.vermilion.opacity(0.32) : Color.clear))
                .shadow(color: .black.opacity(0.075),radius:5,y:3)
        } else {
            content.background(prominent ? Color.vermilion.opacity(0.94) : wash.opacity(0.28), in: Capsule())
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().stroke(LinearGradient(colors: [.white.opacity(0.82), .primary.opacity(0.10)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 0.8))
                .shadow(color: .black.opacity(0.09), radius: 5, y: 3)
        }
    }
}

struct ActionGlass: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduced
    var primary = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .multilineTextAlignment(.center)
            .foregroundStyle(primary ? Color.white : configuration.role == .destructive ? Color.red : Color.primary)
            .padding(.horizontal, 14).padding(.vertical, 5)
            .frame(maxWidth: .infinity, minHeight: 46)
            .contentShape(Capsule())
            .modifier(GlassSurface(prominent: primary))
            .scaleEffect(configuration.isPressed && !reduced ? 0.965 : 1)
            .opacity(enabled ? (configuration.isPressed ? 0.82 : 1) : 0.45)
            .animation(reduced ? nil : .easeOut(duration: 0.14), value: configuration.isPressed)
    }
}
extension View {
    func actionGlass(_ primary: Bool = false) -> some View {
        self.buttonStyle(ActionGlass(primary:primary))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 8, leading: 2, bottom: 8, trailing: 2))
    }
    func paperBackground() -> some View {
        self.scrollContentBackground(.hidden).background(Paper())
    }
}

struct Paper: View {
    @Environment(\.colorScheme) var scheme
    var body: some View {
        let colors = scheme == .dark
            ? [Color(red:0.10,green:0.18,blue:0.26),Color(red:0.045,green:0.08,blue:0.14)]
            : [Color(red:0.99,green:0.96,blue:0.90),Color(red:0.94,green:0.93,blue:0.91)]
        LinearGradient(colors: colors, startPoint:.topLeading, endPoint:.bottomTrailing).ignoresSafeArea()
    }
}

let tabSymbols = ["house","briefcase","folder","message","person"]
struct LegacyTabs: View {
    @Binding var selected: Int
    var labels: [String]
    @Environment(\.accessibilityReduceTransparency) private var solid
    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<5, id:\.self) { i in
                Button { selected = i } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tabSymbols[i] + (i == selected ? ".fill" : ""))
                        Text(labels[i]).font(.caption2.weight(.medium)).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(i == selected ? Color.inkAccent : .primary)
                    .frame(maxWidth:.infinity, minHeight:53)
                    .background(i == selected ? Color.inkAccent.opacity(0.14) : .clear, in:Capsule())
                }.buttonStyle(.plain)
                 .accessibilityAddTraits(i == selected ? .isSelected : [])
            }
        }
        .padding(5).background(.regularMaterial, in: Capsule())
        .background(solid ? Color(uiColor:.systemBackground) : .clear, in:Capsule())
        .overlay(Capsule().stroke(.white.opacity(0.5),lineWidth:0.8))
        .shadow(color:.black.opacity(0.13),radius:10,y:4)
        .padding(.horizontal,15).padding(.vertical,4)
    }
}

struct DutySlip: View {
    let job: Job
    let actor: Actor
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label(actor.contractor ? "驻场任务" : "项目档案", systemImage: "doc.text")
                Spacer()
                Text("YJ / \(job.id)").monospaced()
            }.font(.caption.weight(.medium)).foregroundStyle(.secondary)
            Divider()
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text(job.name).font(.system(.title3, design:.serif, weight:.bold))
                    Text(job.milestone).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                if job.permit != nil {
                    VStack(spacing: 2) {
                        Image(systemName:"checkmark.seal")
                        Text("准予进场").font(.caption2.weight(.bold))
                    }.frame(width:66,height:66).foregroundStyle(Color.inkAccent)
                     .overlay(Circle().stroke(Color.inkAccent,lineWidth:1.5))
                     .overlay(Circle().inset(by:4).stroke(Color.inkAccent,lineWidth:0.6))
                     .rotationEffect(.degrees(-12))
                }
            }
            ClockRow(job:job, actor:actor)
        }
    }
}

struct TabSurface: ViewModifier {
    @Binding var selection: Int
    var labels: [String]
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content
        } else {
            content.toolbar(.hidden, for:.tabBar)
                .safeAreaInset(edge:.bottom) { LegacyTabs(selected:$selection, labels:labels) }
        }
    }
}
