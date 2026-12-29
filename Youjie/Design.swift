import SwiftUI

// 0.10.0 design tokens (Ellen-approved workbench style).
// Light values are the spec; dark values keep the same hues readable.
extension Color {
    static let yjBackground = Color.fde(0xf5f6f8, night: 0x101114)
    static let yjCard = Color.fde(0xffffff, night: 0x1c1d20)
    static let yjBorder = Color.fde(0xe8eaed, night: 0x2e2f33)
    static let yjOrange = Color.fde(0xff5a1f, night: 0xff7a45)
    static let yjBlue = Color.fde(0x2e6bff, night: 0x6b96ff)
    static let yjInk = Color.fde(0x16181d, night: 0xf2f3f5)
    static let yjSecondary = Color.fde(0x8a9099, night: 0x9aa0a8)
    static let yjDoneRed = Color.fde(0xff3b30, night: 0xff453a)
    static let yjTagPurpleBg = Color.fde(0xefedfd, night: 0x2c2947)
    static let yjTagPurple = Color.fde(0x6c5ce7, night: 0xb3a8ff)
    static let yjTagOrangeBg = Color.fde(0xfff0e8, night: 0x40251a)
    static let yjTagGrayBg = Color.fde(0xf2f3f5, night: 0x2a2b2e)
}

/// White card, thin border, radius 18 — the one card shape in 0.10.0.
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

/// Big title + small date + bell with orange unread dot.
/// The bell is a callback so each shell decides where messages live.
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
                .font(.subheadline)
                .foregroundStyle(Color.yjSecondary)
            Spacer()
            Button { onBell?() } label: {
                Image(systemName: "bell")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(Color.yjInk)
                    .frame(width: 40, height: 40)
                    .background(Color.yjCard, in: Circle())
                    .shadow(color: Color.black.opacity(0.08), radius: 6, y: 2)
                    .overlay(alignment: .topTrailing) {
                        if unread > 0 {
                            Circle().fill(Color.yjOrange)
                                .frame(width: 9, height: 9)
                                .overlay(Circle().stroke(Color.yjCard, lineWidth: 1.5))
                                .offset(x: -7, y: 7)
                        }
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(unread > 0 ? "消息，\(unread) 条未读" : "消息")
        }
        .padding(.top, 8)
    }
}

/// One row of four small stat cards: label + number only.
/// The first (hot) number is orange, the rest ink.
struct StatRow: View {
    let stats: [(label: String, value: String, hot: Bool)]

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Array(stats.enumerated()), id: \.offset) { _, stat in
                VStack(alignment: .leading, spacing: 5) {
                    Text(stat.label)
                        .font(.caption2)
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
                .padding(.vertical, 11)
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
        case .gray: return .yjSecondary
        }
    }
}

/// DoneSinks row: hollow check circle, title + subtitle, status tag.
/// Finished rows get the red filled check; DoneSinks itself strikes
/// the text through and sinks the row below the 已完成 line.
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
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold)).foregroundStyle(finished ? Color.yjSecondary : Color.yjInk)
                if !subtitle.isEmpty {
                    Text(subtitle).font(.caption).foregroundStyle(Color.yjSecondary)
                }
            }
            Spacer(minLength: 0)
            if !tag.isEmpty && !finished {
                Text("· " + tag)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(tone.foreground)
                    .padding(.horizontal, 9).padding(.vertical, 4)
                    .background(tone.background, in: Capsule())
            }
        }
        .padding(.vertical, 11)
        .contentShape(Rectangle())
    }
}

/// Enterprise home 下周 orange bars, Mon–Fri. Heights are illustrative
/// demo scheduling, same as the approved mockup.
struct WeekBars: View {
    let labels = ["验收", "登记", "开工", "调研", "培训"]
    let heights: [CGFloat] = [64, 44, 56, 50, 58]
    let days = ["周一", "周二", "周三", "周四", "周五"]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("下周").font(.headline).foregroundStyle(Color.yjInk)
                Spacer()
                Text("项目排期").font(.caption).foregroundStyle(Color.yjSecondary)
            }
            HStack(alignment: .bottom, spacing: 26) {
                ForEach(Array(labels.enumerated()), id: \.offset) { index, label in
                    VStack(spacing: 6) {
                        Text(label).font(.caption2.weight(.semibold)).foregroundStyle(Color.yjSecondary)
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(LinearGradient(colors: [Color.fde(0xff7a3d), Color.yjOrange],
                                                 startPoint: .top, endPoint: .bottom))
                            .frame(height: heights[index])
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 8)
            HStack(spacing: 26) {
                ForEach(days, id: \.self) { day in
                    Text(day).font(.caption2).foregroundStyle(Color.yjSecondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 8)
        }
        .yjCard()
    }
}
