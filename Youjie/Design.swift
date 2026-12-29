import SwiftUI

// 0.10.1 design tokens. Sizes copy the approved mockup
// (youjie-redesign/dash-style-v4.html, 375pt wide, CSS px = pt).
// Light values are the spec; dark values keep the same hues readable.
extension Color {
    static let yjBackground = Color.fde(0xf5f6f8, night: 0x101114)
    static let yjCard = Color.fde(0xffffff, night: 0x1c1d20)
    static let yjBorder = Color.fde(0xe8eaed, night: 0x2e2f33)
    static let yjOrange = Color.fde(0xff5a1f, night: 0xff7a45)
    static let yjBlue = Color.fde(0x2e6bff, night: 0x6b96ff)
    static let yjInk = Color.fde(0x16181d, night: 0xf2f3f5)
    static let yjSecondary = Color.fde(0x8a9099, night: 0x9aa0a8)
    static let yjMuted = Color.fde(0xa6acb5, night: 0x8b9099)
    static let yjDoneRed = Color.fde(0xff3b30, night: 0xff453a)
    static let yjDoneGray = Color.fde(0xb3b3b3, night: 0x777777)
    static let yjTagPurpleBg = Color.fde(0xefedfd, night: 0x2c2947)
    static let yjTagPurple = Color.fde(0x6c5ce7, night: 0xb3a8ff)
    static let yjTagOrangeBg = Color.fde(0xfff0e8, night: 0x40251a)
    static let yjTagGrayBg = Color.fde(0xf2f3f5, night: 0x2a2b2e)
    static let yjTagGray = Color.fde(0x6b7280, night: 0xa6acb5)
    static let yjTabGray = Color.fde(0x9aa0a8, night: 0x8b9099)
}

/// White panel, 1pt border, radius 18, padding 16 — mockup `.panel`.
struct YJCard: ViewModifier {
    var padding: CGFloat = 16
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.yjCard, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.yjBorder, lineWidth: 1))
    }
}

extension View {
    func yjCard(padding: CGFloat = 16) -> some View { modifier(YJCard(padding: padding)) }
}

/// Panel header: 16pt bold title + 12pt pill on the right — mockup `.ph`.
struct PanelTitle: View {
    let title: String
    var more: String = ""
    var action: (() -> Void)? = nil

    var body: some View {
        HStack {
            Text(title).font(.system(size: 16, weight: .bold)).foregroundStyle(Color.yjInk)
            Spacer()
            if !more.isEmpty {
                Button { action?() } label: {
                    Text(more)
                        .font(.system(size: 12))
                        .foregroundStyle(Color.yjTagGray)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .stroke(Color.fde(0xe3e5e9, night: 0x33353a), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .disabled(action == nil)
            }
        }
    }
}

/// Big title 29pt + small date 13.5pt + 40pt white bell with orange dot.
/// Mockup `.apphead` / `.bell`. No switch-account text here; that lives
/// on the profile tab.
struct AppHeader: View {
    let title: String
    var unread: Int = 0
    var onBell: (() -> Void)? = nil

    private var dateText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日"
        return formatter.string(from: Date())
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(title)
                .font(.system(size: 29, weight: .bold))
                .foregroundStyle(Color.yjInk)
                .accessibilityAddTraits(.isHeader)
            Text(dateText)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(Color.yjSecondary)
            Spacer()
            Button { onBell?() } label: {
                Image(systemName: "bell")
                    .font(.system(size: 20, weight: .regular))
                    .foregroundStyle(Color.fde(0x3c4046, night: 0xd6d9de))
                    .frame(width: 40, height: 40)
                    .background(Color.yjCard, in: Circle())
                    .shadow(color: Color(red: 40/255, green: 44/255, blue: 52/255).opacity(0.10), radius: 6, y: 3)
                    .overlay(alignment: .topTrailing) {
                        if unread > 0 {
                            Circle().fill(Color.yjOrange)
                                .frame(width: 8, height: 8)
                                .overlay(Circle().stroke(Color.yjCard, lineWidth: 1.5))
                                .offset(x: -10, y: 8)
                        }
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(unread > 0 ? "消息，\(unread) 条未读" : "消息")
        }
        .padding(.top, 8)
    }
}

/// One week, Monday first, today a 36pt blue circle — mockup `.week`.
/// Hand-drawn in 0.10.1: the SwiftPieces DateStrip brought its own
/// month header, Sunday start and tall pill, which is not the mockup.
/// Tapping another day slides the circle over.
struct WeekStrip: View {
    @Binding var selection: Date
    @Namespace private var circleSpace
    @Environment(\.accessibilityReduceMotion) private var reduced

    private var days: [Date] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2 // Monday
        let today = calendar.startOfDay(for: Date())
        let monday = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: monday) }
    }

    var body: some View {
        let calendar = Calendar(identifier: .gregorian)
        HStack(spacing: 0) {
            ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                let isToday = calendar.isDateInToday(day)
                let isSelected = calendar.isDate(day, inSameDayAs: selection)
                Button {
                    withAnimation(reduced ? nil : .spring(response: 0.38, dampingFraction: 0.82)) {
                        selection = day
                    }
                } label: {
                    VStack(spacing: 7) {
                        Text(["一", "二", "三", "四", "五", "六", "日"][index])
                            .font(.system(size: 12, weight: isToday ? .bold : .regular))
                            .foregroundStyle(isToday ? Color.yjBlue : Color.yjMuted)
                        Text("\(calendar.component(.day, from: day))")
                            .font(.system(size: 16.5, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(isSelected ? Color.white : Color.fde(0x3c4046, night: 0xd6d9de))
                            .frame(width: 36, height: 36)
                            .background {
                                if isSelected {
                                    Circle().fill(Color.yjBlue)
                                        .shadow(color: Color.yjBlue.opacity(0.38), radius: 8, y: 6)
                                        .matchedGeometryEffect(id: "weekCircle", in: circleSpace)
                                }
                            }
                    }
                    .frame(width: 40)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
                .accessibilityLabel("\(calendar.component(.month, from: day))月\(calendar.component(.day, from: day))日")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(.horizontal, 4)
    }
}

/// One row of four small stat cards: label + number only — mockup `.stats`.
/// The first (hot) number is orange, the rest ink.
struct StatRow: View {
    let stats: [(label: String, value: String, hot: Bool)]

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Array(stats.enumerated()), id: \.offset) { _, stat in
                VStack(alignment: .leading, spacing: 5) {
                    Text(stat.label)
                        .font(.system(size: 10.5))
                        .foregroundStyle(Color.yjSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(stat.value)
                        .font(.system(size: 21, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(stat.hot ? Color.yjOrange : Color.yjInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .padding(.horizontal, 10)
                .padding(.top, 11).padding(.bottom, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.yjCard, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.yjBorder, lineWidth: 1))
            }
        }
    }
}

enum YJTagTone {
    case purple, orange, gray
    var background: Color {
        switch self {
        case .purple: return .yjTagPurpleBg
        case .orange: return .yjTagOrangeBg
        case .gray: return .yjTagGrayBg
        }
    }
    var foreground: Color {
        switch self {
        case .purple: return .yjTagPurple
        case .orange: return Color.fde(0xe64a12, night: 0xff9a6b)
        case .gray: return .yjTagGray
        }
    }
}

/// DoneSinks row — mockup `.checkrow`: 25pt hollow check circle,
/// 15pt one-line title, 12pt subtitle, 11pt status tag.
/// Finished rows get the red filled check; DoneSinks strikes the
/// text through and sinks the row below the 已完成 line.
struct TodoCheckRow: View {
    let title: String
    let subtitle: String
    var tag: String = ""
    var tone: YJTagTone = .gray
    var finished: Bool = false

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .stroke(finished ? Color.yjDoneRed : Color.fde(0xd8dce2, night: 0x3a3b3f), lineWidth: 1.8)
                    .background(Circle().fill(finished ? Color.yjDoneRed : Color.clear))
                    .frame(width: 25, height: 25)
                if finished {
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(finished ? Color.yjDoneGray : Color.yjInk)
                    .lineLimit(1)
                    .truncationMode(.tail)
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(finished ? Color.fde(0xc9cdd3, night: 0x6a6e75) : Color.yjMuted)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 0)
            if !tag.isEmpty && !finished {
                Text("· " + tag)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(tone.foreground)
                    .lineLimit(1)
                    .padding(.horizontal, 9).padding(.vertical, 4)
                    .background(tone.background, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            }
        }
        .padding(.horizontal, 2)
        .padding(.vertical, 13)
        .contentShape(Rectangle())
    }
}

/// Enterprise home 下周 orange bars, Mon–Fri — mockup `.bars`:
/// 34pt wide bars, 26pt gaps, 11.5pt labels. Heights are the
/// mockup's illustrative demo scheduling.
struct WeekBars: View {
    let labels = ["验收", "登记", "开工", "调研", "培训"]
    let heights: [CGFloat] = [64, 44, 56, 50, 58]
    let days = ["周一", "周二", "周三", "周四", "周五"]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PanelTitle(title: "下周", more: "↗ 项目排期")
            HStack(alignment: .bottom, spacing: 26) {
                ForEach(Array(labels.enumerated()), id: \.offset) { index, label in
                    VStack(spacing: 6) {
                        Text(label)
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(Color.fde(0x3c4046, night: 0xd6d9de))
                        UnevenRoundedRectangle(topLeadingRadius: 6, bottomLeadingRadius: 3,
                                               bottomTrailingRadius: 3, topTrailingRadius: 6,
                                               style: .continuous)
                            .fill(LinearGradient(colors: [Color.fde(0xff7a3d), Color.yjOrange],
                                                 startPoint: .top, endPoint: .bottom))
                            .frame(width: 34, height: heights[index])
                    }
                    .frame(width: 34)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 16)
            HStack(spacing: 26) {
                ForEach(days, id: \.self) { day in
                    Text(day)
                        .font(.system(size: 11.5))
                        .foregroundStyle(Color.yjMuted)
                        .frame(width: 34)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 8)
        }
        .yjCard()
    }
}

/// Floating capsule tab bar — mockup `.tabbar`: 64pt tall, radius 32,
/// white 82% over blur, thin line icons, ink when selected, gray else.
/// The system tab bar is hidden wherever this is used; the unread
/// count rides on the message icon as a numeric badge.
struct FloatingTabBar: View {
    let items: [(label: String, icon: String)]
    @Binding var selection: Int
    var badgeIndex: Int = 3
    var badgeCount: Int = 0
    @Environment(\.accessibilityReduceTransparency) private var solid

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                let selected = index == selection
                Button { selection = index } label: {
                    VStack(spacing: 3) {
                        Image(systemName: item.icon)
                            .font(.system(size: 21, weight: .regular))
                            .frame(width: 24, height: 24)
                            .overlay(alignment: .topTrailing) {
                                if index == badgeIndex && badgeCount > 0 {
                                    Text("\(badgeCount)")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 4)
                                        .frame(minWidth: 16, minHeight: 16)
                                        .background(Color.yjDoneRed, in: Capsule())
                                        .offset(x: 10, y: -6)
                                }
                            }
                        Text(item.label)
                            .font(.system(size: 10.5, weight: selected ? .bold : .regular))
                            .lineLimit(1)
                    }
                    .foregroundStyle(selected ? Color.yjInk : Color.yjTabGray)
                    .frame(maxWidth: .infinity, minHeight: 64)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(index == badgeIndex && badgeCount > 0
                                    ? "\(item.label)，\(badgeCount) 条未读" : item.label)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .frame(height: 64)
        .background {
            if solid {
                Capsule().fill(Color.yjCard)
            } else {
                Capsule().fill(Color.yjCard.opacity(0.82))
                    .background(.ultraThinMaterial, in: Capsule())
            }
        }
        .overlay(Capsule().stroke(Color.black.opacity(0.05), lineWidth: 0.5))
        .shadow(color: Color(red: 40/255, green: 44/255, blue: 52/255).opacity(0.14), radius: 16, y: 12)
        .padding(.horizontal, 22)
        .padding(.bottom, 22)
    }
}
