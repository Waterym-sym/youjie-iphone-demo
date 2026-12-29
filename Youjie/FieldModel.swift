import Foundation

enum DeskPage: String, CaseIterable, Hashable {
    case today = "今日", tasks = "全部事项", agenda = "会议安排", logs = "驻场日志", write = "记录日志", note = "日志详情", deskwork = "工作任务"
    case offer = "机会", terms = "合作安排", agree = "确认合作", decline = "无法承接", response = "响应记录", rules = "机会说明", leads = "售前协助", visit = "拜访跟进", diagnose = "诊断与建议"
    case project = "项目", projects = "全部项目", phase = "交付节点", compare = "退回与补件", editor = "成果草稿", check = "提交复核", result = "提交回执", versions = "版本记录", version = "成果快照", track = "交接进度", risk = "现场问题", risks = "问题跟踪", archive = "项目归档", bench = "现场工作台", work = "任务详情", assign = "任务分工", survey = "现场调研", journal = "实施日志", qa = "质量自检", fix = "缺陷与复测", release = "部署与培训", tickets = "售后工单", ticket = "工单详情", repair = "处理与复测"
    case msg = "消息", event = "事件详情", topics = "协作话题", thread = "任务讨论"
    case me = "我的", profile = "FDE 档案", edit = "编辑档案", proof = "资料核验", calendar = "可用档期", money = "本方结算", bill = "款项详情", settings = "偏好设置", team = "合作身份", access = "授权范围", dispute = "账款核对"
    static let roots: [Self] = [.today,.offer,.project,.msg,.me]
    static let scoped: Set<Self> = [.work,.survey,.journal,.qa,.fix,.release,.thread]
}
struct DeskRoute: Hashable {
    let page: DeskPage
    var index = 1
    var item = -1
}
enum Handoff: String {
    case locked = "上期未结束", pending = "待响应", declined = "等待有解处理", wait = "等待启动", fund = "待登记启动款", ready = "执行中", returned = "待补件", review = "有解审核中", passed = "待转交企业", forward = "待企业签收", receipt = "待企业验收", feedback = "待有解转达", accepted = "待登记尾款", paid = "已归档"
    var active: Bool { self == .ready || self == .returned }
    var contracted: Bool { ![.pending,.declined].contains(self) }
}
enum FieldStep: String {
    case open = "待接收", doing = "进行中", review = "待复核", done = "已复核"
}
struct FieldDocument {
    var body = "", file = "", link = "", comment = ""
    var valid: Bool {
        let url = URL(string: link)
        let validLink = url?.scheme?.lowercased() == "https" && !(url?.host ?? "").isEmpty
        return !body.deskTrimmed.isEmpty && (link.isEmpty ? !file.isEmpty : validLink)
    }
}
extension String {
    var deskTrimmed: String { trimmingCharacters(in:.whitespacesAndNewlines) }
}
struct FieldStage {
    let id: Int
    let title: String
    let standard: String
    let fee: Int
    var state: Handoff
    var owner = 0, round = 1
    var instruction = ""
    var step: FieldStep = .open
    var survey = "", training = ""
    var journals = [String](), repairs = [String]()
    var qa = [0,0,0]
    var draft = FieldDocument(), docs = [FieldDocument]()
    var trail = [String]()
    var chat = ["项目经理\n请保留异常样例和人工复核依据。"]
    var awaitingReply = false
    var project: String { id < 3 ? "园区报表" : "采购对账" }
    var last: Bool { id == 2 || id == 4 }
    var number: Int { id < 3 ? id + 1 : id - 2 }
    var label: String { "\(project) · 第\(number)期" }
    var worker: String { ["本人","团队成员","联合伙伴"][owner] }
    var missing: DeskPage? {
        if survey.isEmpty { return .survey }
        if journals.isEmpty { return .journal }
        if qa != [1,1,1] { return .qa }
        if last && training.isEmpty { return .release }
        return nil
    }
    var next: String {
        guard state.active else { return state.rawValue }
        switch step {
        case .open: return "接收\(title)任务"
        case .doing: return missing?.rawValue ?? "申请任务复核"
        case .review: return owner == 0 ? "等待有解复核" : "复核团队成果"
        case .done: return state == .returned ? "补交\(title)材料" : "提交\(title)材料"
        }
    }
    var nextPage: DeskPage {
        if !state.active { return .track }
        if step == .done { return state == .returned ? .compare : .editor }
        return .work
    }
    mutating func start(_ who: Int) -> Bool {
        guard state.active, step == .open, owner == who else { return false }
        step = .doing
        trail.append("\(worker)已接收任务")
        return true
    }
    mutating func test(_ n:Int, passed:Bool, proof:String = "") {
        guard step == .doing, state.active, qa.indices.contains(n) else { return }
        if qa[n] == -1 {
            guard !proof.deskTrimmed.isEmpty else { return }
            repairs.append("第\(round)轮 · 检查 \(n+1) · \(passed ? "复测通过" : "复测失败")\n\(proof)")
        }
        qa[n] = passed ? 1 : -1
    }
    mutating func request(_ who:Int) -> Bool {
        guard state.active, step == .doing, owner == who, missing == nil else { return false }
        step = .review
        trail.append("第\(round)轮 · 已申请任务复核")
        return true
    }
    mutating func rework() {
        round += 1
        step = .doing
        qa[1] = -1
        trail.append("第\(round)轮 · 需复测异常样例")
    }
    mutating func verify(byTeam:Bool, pass:Bool) {
        guard state.active, step == .review, byTeam == (owner != 0) else { return }
        if pass { step = .done; trail.append("任务复核通过") }
        else { rework() }
    }
    var revision: String { "\(id)/\(round)/\(docs.count)" }
    mutating func send(_ token:String, offline:Bool) -> String? {
        guard state.active, step == .done, missing == nil, token == revision else { return "工作状态已变化，请返回核对本期任务。" }
        guard draft.valid else { return "请填写正文，并添加附件或有效的 HTTPS 链接。" }
        guard !offline else { return "网络不可用。草稿已保留，恢复后可再次提交。" }
        docs.append(draft)
        draft = FieldDocument()
        state = .review
        trail.append("v\(docs.count) 已提交有解")
        return nil
    }
}
struct DeskNotice {
    let text: String
    let route: DeskRoute
    var read = false
}
struct DeskIssue {
    let stage: Int
    let body: String
    var state = 0
}
struct DeskBill {
    let index: Int
    let start: Bool
    let amount: Int
    let status: Int
    var key: Int { start ? 5 : index }
    var type: String { start ? "启动款" : "尾款" }
    var label: String { ["未开放","待登记","已登记"][status] }
}
struct FieldBook {
    var stages = [
        FieldStage(id:0,title:"字段梳理",standard:"核对字段清单与导出列",fee:9000,state:.paid,step:.done,docs:[FieldDocument(body:"导出字段与样例已核对。",file:"字段清单.pdf")],trail:["企业已验收","有解已登记尾款"]),
        FieldStage(id:1,title:"报表验证",standard:"补齐异常样例、复测结果和人工复核记录",fee:9000,state:.returned,round:2,docs:[FieldDocument(body:"常规报表已核对。",file:"核对清单.pdf",comment:"缺少异常样例"),FieldDocument(body:"已补充空值样例。",file:"验证记录.pdf",comment:"请附异常数据的复测结果和人工复核记录。")],trail:["v1 退回 · 缺少异常样例","v2 退回 · 缺少人工复核记录"]),
        FieldStage(id:2,title:"上线交接",standard:"核对试运行、回退方案与培训记录",fee:6000,state:.locked),
        FieldStage(id:3,title:"流程梳理",standard:"列明对账差异与人工处理规则",fee:6000,state:.pending),
        FieldStage(id:4,title:"交付验证",standard:"抽样核对差异，交接操作手册并培训",fee:9000,state:.locked)
    ]
    var notices = [
        DeskNotice(text:"项目周会定在周四上午",route:DeskRoute(page:.agenda),read:true),
        DeskNotice(text:"采购对账发来合作邀请",route:DeskRoute(page:.terms,index:3)),
        DeskNotice(text:"报表验证 v2 需要补件",route:DeskRoute(page:.compare))
    ]
    var notes = ["现场观察\n导出后还要手动比对空值，周会确认处理规则。"]
    var noteStages = [1]
    var issues = [DeskIssue]()
    var version = 3, response = "", visitLog = [String](), diagnosis = ""
    var prepared = false, offline = false, mask = false, reduce = false
    var city = "示例城市", skills = "业务调研、数据验证", proof = 0
    var available = Set([25,26]), selected = 1
    var ticket = 0, serviceType = 0, serviceLog = [String]()
    var disputes = [Int:String](), answered = Set<Int>()
    var ticketStatus: String { ["待接收","处理中","待确认","待评估","已关闭"][ticket] }
    var leadStatus: String { diagnosis.isEmpty ? (visitLog.isEmpty ? "待拜访" : "待诊断") : "已交回" }
    var unread: Int { notices.filter { !$0.read }.count }
    var bills: [DeskBill] {
        var list = [DeskBill]()
        for p in stages where p.id < 3 || stages[3].state.contracted {
            if p.id == 3 {
                let status = p.state == .wait ? 0 : (p.state == .fund ? 1 : 2)
                list.append(DeskBill(index:p.id,start:true,amount:3000,status:status))
            }
            list.append(DeskBill(index:p.id,start:false,amount:p.fee,status:p.state == .paid ? 2 : (p.state == .accepted ? 1 : 0)))
        }
        return list
    }
    var total: Int { bills.filter { $0.status == 2 }.reduce(0) { $0 + $1.amount } }
    func amount(_ value:Int) -> String { mask ? "••••••" : "¥" + value.formatted(.number.locale(Locale(identifier:"en_US"))) }
    func current(_ id:Int) -> Int {
        let ids = id < 3 ? [0,1,2] : [3,4]
        return ids.first { stages[$0].state != .paid } ?? ids.last!
    }
    mutating func notify(_ text:String,_ page:DeskPage,_ index:Int = 1,_ item:Int = -1) {
        notices.append(DeskNotice(text:text,route:DeskRoute(page:page,index:index,item:item)))
    }
    mutating func respond(_ v:Int, reason:String? = nil) -> Bool {
        guard stages[3].state == .pending, version == v, reason?.deskTrimmed.isEmpty != true else { return false }
        stages[3].state = reason == nil ? .wait : .declined
        response = reason ?? "已确认本团队承接两期工作。"
        notify(stages[3].state.rawValue,.response,3)
        return true
    }
    var actions: [(String,Int,Handoff)] {
        var list = [(String,Int,Handoff)]()
        for p in stages {
            func add(_ name:String,_ to:Handoff) { list.append((name,p.id,to)) }
            switch p.state {
            case .pending,.declined: add("有解更新合作安排",.pending)
            case .wait: add("双方确认，启动项目",.fund)
            case .fund: add("登记启动款",.ready)
            case .review: add("有解审核通过",.passed); add("有解退回补件",.returned)
            case .passed: add("转交企业",.forward)
            case .forward: add("企业确认收齐",.receipt); add("企业反馈缺件",.feedback)
            case .receipt: add("企业验收通过",.accepted); add("企业反馈问题",.feedback)
            case .feedback: add("有解转达补件要求",.returned)
            case .accepted: add("有解登记尾款",.paid)
            default: break
            }
        }
        return list
    }
    mutating func advance(_ i:Int,_ to:Handoff) {
        guard actions.contains(where: { $0.1 == i && $0.2 == to }) else { return }
        var p = stages[i]
        if to == .pending { version += 1; response = "" }
        if to == .returned {
            let n = p.docs.count-1
            p.docs[n].comment = "请补充异常处理记录并重新验证。"
            p.draft = FieldDocument(body:p.docs[n].body)
            p.rework()
        }
        if to == .paid && !p.last { stages[i+1].state = .ready }
        p.state = to
        p.trail.append(to.rawValue)
        stages[i] = p
        notify(p.project + " · " + to.rawValue,to == .pending ? .terms : .phase,i)
    }
    mutating func service(_ type:Int,_ record:String, passed:Bool) {
        guard ticket == 1, !record.deskTrimmed.isEmpty else { return }
        serviceType = type
        ticket = type == 0 ? (passed ? 2 : 1) : 3
        serviceLog.append(record + "\n" + ticketStatus)
        notify("导出缺列 · " + ticketStatus,.ticket,0)
    }
    mutating func resolveTicket(close:Bool) {
        guard [2,3].contains(ticket) else { return }
        ticket = close ? 4 : 1
        serviceLog.append(close ? "有解已确认关闭" : "有解要求重新处理")
        notify(serviceLog.last!,.ticket,0)
    }
}
