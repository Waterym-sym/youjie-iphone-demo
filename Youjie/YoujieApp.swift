import SwiftUI
import UniformTypeIdentifiers

@main
struct YoujieApp: App {
    var body: some Scene { WindowGroup { FieldEntry() } }
}

enum Shortcut: Hashable {
    case job(Int), availability, settlement
}

struct Workspace: View {
    @State private var paths = Array(repeating: NavigationPath(), count: 5)
    @ViewBuilder private func destination(_ item: Shortcut) -> some View {
        switch item {
        case .job(let i): openJob(i)
        case .availability: Schedule(days:$days,actor:actor,jobs:jobs)
        case .settlement: amounts
        }
    }
    @State private var jobs = Job.examples()
    @State private var actor: Actor = .fde
    @State private var loggedIn = false
    @State private var accounts = false
    @State private var selected = 0
    @State private var days: [Actor:Set<Date>] = [:]
    @State private var previewProject = false
    init() {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        // Only explicit preview launches can skip the demo login.
        if ["-today","-project","-dispatch","-enterprise"].contains(where: { args.contains($0) }) {
            _loggedIn = State(initialValue: true)
        }
        if args.contains("-dispatch") { _actor = State(initialValue: .pm) }
        if args.contains("-enterprise") { _actor = State(initialValue: .admin) }
        _previewProject = State(initialValue: args.contains("-project"))
        #endif
    }
    var tabs: [String] { [actor.contractor ? "今日" : actor.client ? "首页" : "调度室",actor.contractor ? "机会" : actor.client ? "需求" : "派单","项目","消息","我的"] }
    private func openJob(_ i: Int) -> some View {
        JobPage(job: $jobs[i], actor: actor) { who, date in
            let day = Calendar.current.startOfDay(for: date)
            return !days[who,default:[]].contains(day) && !jobs.indices.contains { j in
                i != j && jobs[j].fde == who && jobs[j].stage.rawValue >= Stage.invite.rawValue &&
                jobs[j].stage.progress < 5 && Calendar.current.isDate(day,inSameDayAs:jobs[j].rosterDay)
            }
        }
    }
    @State private var creating = false
    @State private var name = ""
    @State private var goal = ""
    @State private var stars: Set<String> = []
    @State private var filter = 0
    @State private var query = ""
    private let opportunities = ["示例机会 A", "示例机会 B", "示例机会 C"]
    var permitted: [Int] { jobs.indices.filter { jobs[$0].canSee(actor) } }
    var labels: [String] { [actor.start,actor.pool,"项目","消息","我的"] }

    @ViewBuilder var accountList: some View {
        List(Actor.allCases) { a in
            Button(a.rawValue) {
                paths = Array(repeating: NavigationPath(), count: 5)
                actor = a
                selected = 0
                accounts = false
                loggedIn = true
                filter = 0
                query = ""
            }.actionGlass(actor == a)
        }.paperBackground().navigationTitle("模拟账号")
    }
    func link(_ i: Int, todo: Bool = false) -> some View {
        let job = jobs[i]
        return NavigationLink {
            openJob(i)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text(todo ? job.task : job.name).font(.headline)
                Text(todo ? job.name : "#YJ-\(job.id) · \(job.stage.title)").font(.subheadline).foregroundStyle(.secondary)
                if job.stage.progress > 0 { ClockRow(job: job, actor: actor) }
                if actor.contractor && job.stage.progress > 0 { Text("预计结算 " + job.expected.formatted(date: .abbreviated, time: .omitted)).font(.caption) }
            }.padding(.vertical, 5)
        }
    }
    @ViewBuilder var home: some View {
        let featured = (actor.client || actor.contractor) ? permitted.first(where: { jobs[$0].stage.progress > 0 && jobs[$0].stage.progress < 5 }) : nil
        let todos = permitted.filter { jobs[$0].owner == actor || (actor == .member && jobs[$0].stage == .receipt) }
        Section {
            if actor.client || actor.contractor {
                if let i = featured {
                    VStack(spacing: 16) {
                        DutySlip(job: jobs[i], actor: actor)
                        Button { paths[0].append(Shortcut.job(i)) } label: {
                            Label(jobs[i].canAct(actor) ? jobs[i].task : "查看履约详情", systemImage: jobs[i].stage.upload && actor.contractor ? "seal" : "doc.text.magnifyingglass")
                        }.buttonStyle(ActionGlass(primary:true))
                    }.padding(.vertical, 6)
                }
            } else {
                LabeledContent("在管项目", value: "\(permitted.filter { jobs[$0].stage.progress > 0 && jobs[$0].stage != .done }.count)")
                LabeledContent("待我处理", value: "\(todos.count)")
                if actor == .finance {
                    LabeledContent("合同合计", value: "¥\(permitted.reduce(0) { $0 + jobs[$1].price })")
                }
            }
        } header: { Text("有解 · " + actor.rawValue) }
        if actor.contractor {
            HStack(spacing:12) {
                Button { paths[0].append(Shortcut.availability) } label: { Label("档期日历", systemImage:"calendar") }
                Button { paths[0].append(Shortcut.settlement) } label: { Label("结算日历", systemImage:"creditcard") }
            }.actionGlass()
        }
        if actor == .admin { Button("提交新需求") { creating = true }.actionGlass(true) }
        let remaining = todos.filter { $0 != featured }
        Section(featured != nil && remaining.count < todos.count ? "其他待办" : "待我处理") {
            if remaining.isEmpty { Text("暂无其他待办") }
            ForEach(remaining, id: \.self) { i in link(i, todo: true) }
        }
        if actor.financeAccess && !actor.contractor { finance }
    }
    var finance: some View {
        Button { paths[selected].append(Shortcut.settlement) } label: { Label(actor.contractor ? "结算日历" : actor.moneyTitle, systemImage:"creditcard") }.actionGlass()
    }
    var amounts: some View {
            List {
                ForEach(permitted.filter { jobs[$0].stage.rawValue >= Stage.assign.rawValue }, id: \.self) { i in
                    Section("¥\(actor.contractor ? jobs[i].fee : jobs[i].price)") { link(i) }
                }
            }.paperBackground().navigationTitle(actor.contractor ? "结算日历" : actor.moneyTitle)
    }
    @ViewBuilder func directory(_ tab: Int) -> some View {
        let matches = permitted.filter { i in
            let j = jobs[i]
            let scope = tab == 2 ? j.stage.progress > 0 : !actor.contractor || j.stage == .invite
            return scope && (filter == 0 || (j.canAct(actor) && j.stage != .done)) &&
                (query.isEmpty || j.name.localizedCaseInsensitiveContains(query))
        }
        Picker("筛选", selection: $filter) {
            Text("全部").tag(0)
            Text("待我处理").tag(1)
        }.pickerStyle(.segmented)
        if actor == .admin && tab == 1 { Button("提交新需求") { creating = true }.actionGlass(true) }
        if matches.isEmpty { Text("没有匹配的业务").foregroundStyle(.secondary) }
        ForEach(matches,id: \.self) { i in link(i) }
        if actor.contractor && tab == 1 && filter == 0 {
            Section("机会池") {
                ForEach(opportunities.filter { query.isEmpty || $0.contains(query) }, id: \.self) { title in
                    NavigationLink(title) {
                        let key = actor.rawValue + title
                        List {
                            Text("驻场实施 · 有解定向派单")
                            Button(stars.contains(key) ? "取消关注" : "关注机会") {
                                if stars.contains(key) { stars.remove(key) } else { stars.insert(key) }
                            }.actionGlass()
                        }.paperBackground().navigationTitle(title)
                    }
                }
            }
        }
    }
    @ViewBuilder var inbox: some View {
        let ids = permitted.filter { jobs[$0].messages.contains { $0.recipient == actor } }
        if ids.isEmpty { Text("暂无消息") }
        ForEach(ids, id: \.self) { i in
            ForEach(jobs[i].messages.filter { $0.recipient == actor }) { n in
                NavigationLink {
                    openJob(i).onAppear {
                        if let j = jobs[i].messages.firstIndex(where: { $0.id == n.id }) {
                            jobs[i].messages[j].read = true
                        }
                    }
                } label: {
                    VStack(alignment: .leading) {
                        Text((n.read ? "" : "● ") + n.text)
                        Text(jobs[i].name).font(.subheadline)
                        Text(n.date, style: .time).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
    @ViewBuilder func contents(_ tab: Int) -> some View {
        switch tab {
        case 0: home
        case 1,2: directory(tab)
        case 3: inbox
        default:
            Section("模拟账号") {
                Button(actor.rawValue) { accounts = true }.actionGlass()
                if actor.financeAccess { finance }
                Button("退出登录") {
                    name = ""
                    goal = ""
                    previewProject = false
                    paths = Array(repeating: NavigationPath(), count: 5)
                    loggedIn = false
                }.actionGlass()
            }
            Section("仅本次运行有效") {
                Button("重置演示", role: .destructive) {
                    paths = Array(repeating: NavigationPath(), count: 5)
                    jobs = Job.examples()
                    days = [:]
                    stars = []
                    actor = .fde
                    selected = 0
                }.actionGlass()
            }
        }
    }
    var body: some View {
        Group {
            if loggedIn {
                TabView(selection: $selected) {
                    ForEach(0..<5,id: \.self) { tab in
                        NavigationStack(path:$paths[tab]) {
                            List {
                                if tab == 1 || tab == 2 {
                                    TextField("搜索项目或机会", text: $query).textFieldStyle(.roundedBorder)
                                }
                                contents(tab)
                            }
                                .paperBackground()
                                .navigationDestination(isPresented: Binding(get:{tab == 0 && previewProject},set:{if tab == 0 {previewProject = $0}})) { openJob(0) }
                                .navigationDestination(for: Shortcut.self) { destination($0) }
                                .navigationTitle(labels[tab])
                                .toolbar {
                                    ToolbarItem(placement: .navigationBarTrailing) {
                                        Button { accounts = true } label: { Label("切换模拟身份",systemImage: "person.crop.circle") }
                                    }
                                }

                        }.modifier(TabSurface(selection:$selected, labels:tabs)).tabItem {
                            Label(tabs[tab],systemImage: tabSymbols[tab])
                        }.tag(tab)
                    }
                }.id(actor)
                    .tint(Color.inkAccent)
                    .preferredColorScheme(actor.contractor || actor.client ? nil : .dark)
            } else {
                LoginView { _ in accounts = true }
            }
        }
        .sheet(isPresented: $accounts) { NavigationStack { accountList } }
        .sheet(isPresented: $creating) {
            NavigationStack {
                Form {
                    TextField("需求名称", text: $name)
                    TextField("描述业务目标", text: $goal, axis: .vertical)
                    Button("提交给有解运营") {
                        var job = Job(id: (jobs.map(\.id).max() ?? 100) + 1,name: name,goal: goal,stage: .lead)
                        job.messages.append(Notice(recipient: .ops, text: "收到新需求"))
                        jobs.append(job)
                        name = ""
                        goal = ""
                        creating = false
                    }.actionGlass(true).disabled(actor != .admin || name.clean.isEmpty || goal.clean.isEmpty)
                }.paperBackground().navigationTitle("新需求")
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("取消") { creating = false } } }
            }
        }
    }
}

extension String {
    var clean: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

struct JobPage: View {
    @Binding var job: Job
    let actor: Actor
    let available: (Actor, Date) -> Bool
    @State private var day = Date()
    @State private var confirmSeal = false
    @Environment(\.dismiss) private var dismiss
    @State private var action = false
    @State private var reject = false
    @State private var entry = ""
    @State private var candidate: Actor = .fde
    @State private var amount = ""
    @State private var picking = false
    @State private var data: Data?
    @State private var filename = ""
    @State private var error = ""
    @State private var log = ""
    private func begin(_ rejecting: Bool) {
        reject = rejecting
        amount = String(job.price)
        candidate = job.fde
        day = max(job.rosterDay, Date())
        entry = ""
        data = nil
        filename = ""
        error = ""
        action = true
    }
    private func save() {
        if !reject && [.match,.assign,.invite].contains(job.stage) && !available(candidate,day) {
            error = "驻场日冲突，请重新选择日期或退回邀请。"
            return
        }
        let previous = job.stage
        let attachment = data.map { Attachment(id: job.files.count + 1, name: filename, bytes: $0, note: entry.clean) }
        guard job.apply(actor,reject: reject,text: entry.clean,candidate: candidate,
                        amount: Int(amount) ?? 0,file: attachment) else {
            error = "请检查权限、交付文件、候选人或必填字段。"
            return
        }
        if !reject && [.assign,.match].contains(previous) { job.rosterDay = day }
        action = false
        if !job.canSee(actor) { dismiss() }
    }
    @ViewBuilder var form: some View {
        NavigationStack {
            Form {
                Text(job.name)
                if reject {
                    TextField("说明原因", text: $entry, axis: .vertical)
                } else {
                    if let prompt = job.stage.prompt { TextField(prompt,text: $entry,axis: .vertical) }
                    if job.stage == .assign || job.stage == .match {
                        DatePicker("进场日",selection:$day,in:Calendar.current.startOfDay(for: .now)...,displayedComponents:.date)
                        Picker("选择承接人", selection: $candidate) {
                            ForEach(Actor.allCases.filter { $0.contractor && $0 != job.declined }) { a in
                                Text(a.rawValue).tag(a)
                            }
                        }
                    }
                    if job.stage == .match { TextField("方案报价（元）",text: $amount).keyboardType(.numberPad) }
                    if job.stage.upload {
                        Button(filename.isEmpty ? "从文件中选择" : filename) { picking = true }.actionGlass()
                        Text("仅使用脱敏文件，最大 10 MB。本机演示无网络上传。")
                        Text("按住 1.2 秒封印")
                            .font(.headline)
                            .frame(maxWidth:.infinity,minHeight:54)
                            .foregroundStyle(.white)
                            .modifier(GlassSurface(prominent:true))
                            .contentShape(Capsule())
                            .onLongPressGesture(minimumDuration:1.2) { save() }
                            .accessibilityAddTraits(.isButton)
                            .accessibilityAction { confirmSeal = true }
                        Button("改用两步确认") { confirmSeal = true }.actionGlass()
                            .confirmationDialog("封印并提交当前版本？",isPresented:$confirmSeal) {
                                Button("确认封印", action:save)
                            }
                    }
                    if job.stage == .receipt { Text("只确认收齐，不代表验收，不产生付款。") }
                    if job.stage == .review { Text("确认已核对内容与授权，当前文件将向企业开放。") }
                    if job.stage == .accept { Text("正式验收后生成账单。") }
                    if job.stage == .payout { Text("请先核实本方结算。此处仅为演示。") }
                }
                if !error.isEmpty { Text(error).foregroundStyle(.red) }
            }
            .paperBackground()
            .navigationTitle(reject ? "说明原因" : job.stage.action)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { action = false } }
                ToolbarItem(placement: .confirmationAction) { if !job.stage.upload || reject { Button("确认", action: save) } }
            }
            .fileImporter(isPresented: $picking, allowedContentTypes: [.pdf,.plainText,.jpeg,.png]) { result in
                do {
                    let url = try result.get()
                    let allowed = url.startAccessingSecurityScopedResource()
                    defer { if allowed { url.stopAccessingSecurityScopedResource() } }
                    let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
                    guard (1...10485760).contains(size) else { throw CocoaError(.fileReadTooLarge) }
                    data = try Data(contentsOf: url)
                    filename = url.lastPathComponent
                    error = ""
                } catch {
                    data = nil
                    filename = ""
                    self.error = "取件失败，请选择 10 MB 以内的非空文件。"
                }
            }
        }
    }
    var body: some View {
        List {
            if job.canSee(actor) {
                Section(job.milestone) {
                    Text(job.goal)
                    ClockRow(job:job,actor:actor)
                    if job.stage.progress > 0 {
                        NavigationLink(job.permit == nil ? "开工门禁" : "进场许可证") { GateView(job:$job,actor:actor) }
                        NavigationLink("接管包") { Takeover(job:$job,actor:actor,available:available) }
                    }
                    if job.stage.rawValue >= Stage.plan.rawValue {
                        DisclosureGroup("匹配说明书") {
                            Text(actor.client ? "有解交付团队" : job.fde.rawValue)
                            Text(job.fde == .team ? "表单、流程、协同工具" : "示例数据处理")
                            Text("拟进场 " + job.rosterDay.formatted(date:.abbreviated,time:.omitted))
                            Text("进场前核实样本、接口授权、负责人和环境。")
                        }
                    }
                    if !job.pending && job.stage != .access && job.canAct(actor) {
                        Button(job.stage.action) { begin(false) }.actionGlass(true)
                        if let label = job.stage.reject { Button(label) { begin(true) }.actionGlass() }
                    }
                    if !job.changes.isEmpty && (actor == .pm || (actor == job.fde && job.stage == .revise)) {
                        Text("处理说明 " + job.changes)
                    }
                }
                if !job.diagnosis.isEmpty && !actor.contractor { Text(job.diagnosis) }
                if !job.plan.isEmpty { Text(job.plan) }
                if actor.financeAccess && job.stage.rawValue >= Stage.plan.rawValue {
                    Section(actor.moneyTitle) {
                        if !actor.contractor { LabeledContent("合同额",value: "¥\(job.price)") }
                        if actor.contractor || actor == .finance { LabeledContent("本方结算",value: "¥\(job.fee)") }
                        if !actor.contractor, let ref = job.evidence[.bill] { Text("付款凭据 " + ref) }
                        if actor != .admin, let ref = job.evidence[.settle] { Text("结算凭据 " + ref) }
                    }
                }
                ForEach(Array(job.attachments(actor).reversed())) { file in
                    Section("v\(file.id) · \(file.name)") {
                        Text(file.note)
                        Text(file.timestamp,style:.date)
                        Text(file.digest).font(.caption.monospaced()).textSelection(.enabled)
                        Text(file.chain.joined(separator:" · ")).font(.footnote)
                        Text("\(file.bytes.count) 字节")
                        if let text = String(data: file.bytes, encoding: .utf8) { Text(String(text.prefix(500))) }
                    }
                }
                if let ticket = job.evidence[.done] {
                    Section("售后") {
                        Text(ticket)
                        if let reply = job.evidence[.support] { Text(reply) }
                    }
                }
                if actor == job.fde && job.stage.progress > 0 {
                    Section("驻场日志 · 仅本人可见") {
                        TextField("记录驻场进展",text: $log,axis: .vertical)
                        Button("保存日志") { job.logs[actor,default:[]].append(log.clean); log = "" }.actionGlass().disabled(log.clean.isEmpty)
                        ForEach(Array(job.logs[actor,default:[]].indices),id: \.self) { Text(job.logs[actor,default:[]][$0]) }
                    }
                }
            } else { Text("无权查看") }
        }
        .paperBackground()
        .navigationTitle(job.canSee(actor) ? job.name : "项目")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $action) { form }
    }
}
