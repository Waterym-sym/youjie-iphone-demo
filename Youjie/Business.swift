import Foundation
import CryptoKit

enum Actor: String, CaseIterable, Identifiable {
    case fde = "演示 A · 驻场 FDE", team = "演示 B · 团队负责人"
    case ops = "演示 C · 运营", pm = "演示 D · 项目经理", finance = "演示 E · 财务"
    case admin = "演示 F · 企业管理员", member = "演示 G · 企业成员"
    var id: String { rawValue }
    var contractor: Bool { self == .fde || self == .team }
    var client: Bool { self == .member || self == .admin }
    var start: String { contractor ? "今日" : client ? "履约简报" : "调度室" }
    var pool: String { contractor ? "机会" : client ? "需求" : "商机与派单" }
    var moneyTitle: String { contractor ? "个人结算" : client ? "合同账单" : "结算审核" }
    var financeAccess: Bool { contractor || self == .admin || self == .finance }
}

enum Stage: Int, CaseIterable {
    case lead, diagnosis, match, plan, contract, assign, invite, access, work, review
    case receipt, relay, revise, accept, bill, cash, settle, payout, done, support, verify
    var title: String {
        ["需求审核", "诊断确认", "人员匹配", "方案确认", "合同确认", "正式派单", "驻场邀请", "进场授权",
         "实施中", "交付质检", "资料签收", "补件协调", "整改中", "正式验收", "账单待付", "核收款项",
         "结算审核", "确认到账", "已结清", "处理售后", "售后待确认"][rawValue]
    }
    var action: String {
        ["审核并提交诊断", "确认诊断", "推荐人选并出方案", "确认方案", "确认模拟合同", "正式派单", "接受邀请",
         "确认接口授权", "封印交付物", "验封并转交", "拆封并签收", "转请 FDE 补交", "补交新版本", "验收通过",
         "登记线下付款", "复核企业到账", "审核并登记打款", "确认结算到账", "申请售后", "提交处理结果", "确认问题解决"][rawValue]
    }
    var next: Stage {
        switch self {
        case .revise: return .review
        case .receipt: return .accept
        case .verify: return .done
        default: return Stage(rawValue: rawValue + 1) ?? .done
        }
    }
    var progress: Int {
        switch self {
        case .access: return 1
        case .work, .relay, .revise: return 2
        case .review: return 3
        case .receipt, .accept: return 4
        default: return rawValue >= Stage.bill.rawValue ? 5 : 0
        }
    }
    var upload: Bool { self == .work || self == .revise }
    var prompt: String? {
        switch self {
        case .lead: return "诊断意见"
        case .match: return "交付范围与验收条件"
        case .access: return "授权负责人或审批编号"
        case .work, .revise: return "本次交付说明"
        case .accept: return "验收依据"
        case .bill, .cash, .settle: return "线下凭证记录"
        case .done: return "售后问题"
        case .support: return "处理结果"
        default: return nil
        }
    }
    var reject: String? {
        switch self {
        case .invite: return "拒绝邀请"
        case .review: return "退回修改"
        case .receipt: return "反馈缺件"
        case .accept: return "要求整改"
        default: return nil
        }
    }
}

struct Attachment: Identifiable {
    let id: Int
    let name: String
    let bytes: Data
    let note: String
    var released = false
    var timestamp = Date()
    private(set) var digest: String = ""
    var chain: [String] = []
    mutating func seal() { digest = hash }
    private var hash: String { SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined() }
    var verified: Bool { !digest.isEmpty && digest == hash }
}
struct Notice: Identifiable {
    let id = UUID()
    let date = Date()
    let recipient: Actor
    let text: String
    var read = false
}

struct Job: Identifiable {
    let id: Int
    let name: String
    let goal: String
    var stage: Stage
    var fde: Actor = .fde
    var price = 10000
    var diagnosis = ""
    var plan = ""
    var changes = ""
    var logs: [Actor:[String]] = [:]
    var files: [Attachment] = []
    var messages: [Notice] = []
    var evidence: [Stage:String] = [:]
    var declined: Actor?
    var clockStart = Date()
    var rosterDay = Date()
    var expected = Date().addingTimeInterval(12 * 86400)
    var gate: [Int: String] = [:]
    var permit: Date?
    var transfer = ""
    var transferDate: Date?
    var drill = ""
    var pending: Bool { transferDate != nil && drill.isEmpty }
    var limit: Int { pending ? 24 : stage == .review ? 8 : stage == .work ? 48 : 24 }
    var milestone: String { pending ? "接管演练" : stage.title }
    var task: String { pending ? "确认接手" : stage == .access ? "核对开工清单" : stage.action }
    var fee: Int { price / 2 }
    var owner: Actor? {
        if pending { return fde }
        if stage == .access && (0..<3).allSatisfy({ gate[$0] != nil }) { return .pm }
        switch stage {
        case .lead,.match: return .ops
        case .assign,.review,.relay,.support: return .pm
        case .cash,.settle: return .finance
        case .invite,.work,.revise,.payout: return fde
        case .done: return nil
        default: return .admin
        }
    }
    func canSee(_ actor: Actor) -> Bool {
        switch actor {
        case .admin,.ops: return true
        case .member: return stage.progress > 0
        case .pm: return stage.rawValue >= Stage.match.rawValue
        case .finance: return stage.rawValue >= Stage.assign.rawValue
        default: return actor == fde && stage.rawValue >= Stage.invite.rawValue
        }
    }
    func canAct(_ a: Actor) -> Bool {
        canSee(a) && (a == owner || (stage == .receipt && a == .member) || (stage == .done && a.client))
    }
    func attachments(_ a: Actor) -> [Attachment] {
        guard canSee(a) else { return [] }
        return files.filter { a == fde || a == .pm || (a.client && $0.released) }
    }
    mutating func apply(_ actor: Actor, reject: Bool, text: String, candidate: Actor,
                        amount: Int, file: Attachment?) -> Bool {
        guard !pending, stage != .access, canAct(actor) else { return false }
        let old = stage
        if reject {
            guard !text.isEmpty else { return false }
            switch old {
            case .invite:
                declined = fde
                fde = fde == .fde ? .team : .fde
                stage = .assign
            case .receipt,.accept: stage = .relay
            case .review: stage = .revise
            default: return false
            }
            changes = text
        } else {
            guard old.prompt == nil || !text.isEmpty else { return false }
            if old.upload {
                guard let file, file.id == files.count + 1, !file.bytes.isEmpty, file.bytes.count <= 10485760 else { return false }
                var signed = file
                signed.seal()
                signed.chain = ["封印 · " + Date().formatted()]
                files.append(signed)
            }
            if [.review, .receipt, .accept].contains(old) {
                guard files.last?.verified == true else { return false }
                let index = files.count - 1
                files[index].chain.append(old.action + " · " + Date().formatted())
            }
            if old == .review {
                guard !files.isEmpty else { return false }
                files[files.count - 1].released = true
            }
            if old == .match || old == .assign {
                guard candidate.contractor && candidate != declined else { return false }
                if old == .match {
                    guard (1...100000000).contains(amount) else { return false }
                    price = amount
                    plan = text
                }
                fde = candidate
            }
            if old == .lead { diagnosis = text }
            if !text.isEmpty { evidence[old] = text }
            stage = old.next
        }
        clockStart = Date()
        if old == .accept { expected = Date().addingTimeInterval(7 * 86400) }
        let target = owner ?? (old == .payout ? .finance : .admin)
        messages.insert(Notice(recipient: target, text: (reject ? old.reject ?? "退回" : old.action) + " · " + stage.title), at: 0)
        if stage == .receipt { messages.insert(Notice(recipient: .member, text: "新资料待签收"), at: 0) }
        return true
    }
    static func examples() -> [Job] {
        let list: [(String,Stage,Actor)] = [
            ("示例 01 · 表格校验",.work,.fde), ("示例 02 · 任务分发",.invite,.fde),
            ("示例 03 · 数据看板",.access,.fde), ("示例 04 · 报表生成",.review,.team),
            ("示例 05 · 文本整理",.lead,.fde), ("示例 06 · 格式转换",.payout,.fde),
            ("示例 07 · 资料检索",.cash,.team), ("示例 08 · 消息提醒",.done,.fde),
            ("示例 09 · 文档管理",.assign,.team), ("示例 10 · 自动排班",.plan,.fde), ("示例 11 · 批量导出",.match,.fde)]
        return list.enumerated().map { index, item in
            var job = Job(id: index + 101, name: item.0, goal: "核对\(item.0)的演示步骤与结果。", stage: item.1, fde: item.2)
            if job.stage != .lead { job.diagnosis = "核对演示样本。" }
            if job.stage.rawValue >= Stage.plan.rawValue { job.plan = "提交一份示例文档。" }
            if job.stage.progress >= 3 {
                job.files.append(Attachment(id: 1, name: "历史示例.txt", bytes: Data(job.goal.utf8), note: "示例记录", released: job.stage != .review))
            }
            job.clockStart = Date().addingTimeInterval(-3600 * (item.1 == .access ? 52 : item.1 == .review ? 9 : 6))
            job.rosterDay = Date().addingTimeInterval(86400 * Double(index))
            if job.id == 103 {
                job.gate = [0:"脱敏样本记录",2:"验收人已指定",3:"测试环境已复核"]
            }
            if job.stage.progress >= 2 {
                job.gate = [0:"样本记录",1:"审批编号",2:"验收人",3:"环境复核"]
                job.permit = job.clockStart
            }
            if !job.files.isEmpty {
                job.files[0].seal()
                job.files[0].chain = ["示例封印"]
            }
            if let actor = job.owner { job.messages = [Notice(recipient: actor, text: job.stage.title)] }
            return job
        }
    }
}
