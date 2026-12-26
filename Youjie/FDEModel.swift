import Foundation

enum FDEPage: Int, CaseIterable {
    case today, offer, project, messages, profile
    var title: String { ["今日","机会","项目","消息","我的"][rawValue] }
    var icon: String { ["house","paperplane","folder","message","person"][rawValue] }
}
enum FDESheet: String, Identifiable {
    case delivery, draft, verify, versions, success, terms, decline, help, list, bio, payment, meeting, reset
    var id: String { rawValue }
    var title: String {
        switch self {
        case .delivery: return "补交材料"
        case .draft: return "报表验证记录.pdf"
        case .verify: return "确认提交给有解？"
        case .versions: return "版本记录"
        case .success: return "补交成功"
        case .terms: return "合作安排"
        case .decline: return "说明无法承接"
        case .help: return "关于合作邀请"
        case .list: return "我的项目"
        case .bio: return "我的资料"
        case .payment: return "本方收款记录"
        case .meeting: return "项目周会"
        case .reset: return "重置演示数据？"
        }
    }
}
enum FDEDecision: String { case pending = "待响应", agreed = "已确认", explained = "已提交说明" }
struct FDEModel {
    var page = FDEPage.today
    var sheet: FDESheet?
    var phase = 1
    var day = 23
    var responded = false
    var onlyUnread = false
    var masked = false
    var reason = ""
    private(set) var sent = false
    private(set) var decision = FDEDecision.pending
    private(set) var unread: Set<FDESheet> = [.delivery,.terms,.payment]
    var pending: Bool { decision == .pending }
    var version: Int { sent ? 3 : 2 }
    var fee: String { masked ? "¥ ••••••" : "¥18,000" }
    var received: String { masked ? "••••••" : "9,000.00" }
    var canExplain: Bool { !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    mutating func open(_ target: FDESheet) {
        unread.remove(target)
        sheet = target == .delivery && sent ? .versions : target
    }
    mutating func markAll() { unread.removeAll() }
    mutating func submit() {
        guard !sent, sheet == .delivery || sheet == .verify else { return }
        sent = true
        unread.remove(.delivery)
        sheet = .success
    }
    mutating func respond(_ result: FDEDecision) {
        guard pending, result == .agreed && sheet == .terms ||
                result == .explained && sheet == .decline && canExplain else { return }
        decision = result
        responded = true
        sheet = .terms
    }
}
