import SwiftUI

struct RoleShell: View {
    let session: DemoSession
    @ObservedObject var store: DeskSession
    let logout: () -> Void
    @State private var tab = 0
    @State private var paths = Array(repeating:[Int](),count:5)
    @State private var query = ""
    @State private var filter = 0
    @State private var reset = false
    @State private var messageFilter = 0
    @State private var messageSearch = ""
    @State private var demandSearch = ""

    private var role: AppRole { session.role }
    private var staff: Bool { role == .internalTeam }
    private var phases: [WorkspacePhase] { store.book.workspace(role) }
    private var todo: [WorkspacePhase] { phases.filter(\.mine) }
    private var waiting: [WorkspacePhase] { phases.filter { !$0.mine && !$0.locked && !$0.completed } }
    private var inbox: [WorkspaceNotice] { store.book.workspaceNotices.filter { $0.role == role } }
    private var unread: Int { inbox.filter { !$0.read }.count }

    var body: some View {
        TabView(selection:$tab) {
            ForEach(role.tabs.indices,id:\.self) { slot in
                NavigationStack(path:$paths[slot]) {
                    ScrollView {
                        VStack(alignment:.leading,spacing:10) {
                            header(slot)
                            switch slot {
                            case 0: overview(slot)
                            case 1: requests(slot)
                            case 2: projects(slot)
                            case 3: messages(slot)
                            default: profile
                            }
                        }
                        .frame(maxWidth:550,alignment:.leading)
                        .foregroundStyle(Color.pageInk).padding(.top,8).padding(.horizontal,18).padding(.bottom,40)
                    }
                    .background(role.canvas.ignoresSafeArea())
                    .navigationBarHidden(true)
                    .navigationDestination(for:Int.self) { index in
                        PhaseRoom(store:store,role:role,index:index,logout:logout)
                    }
                }
                .tabItem { Label(role.tabs[slot],systemImage:role.tabIcons[slot]) }
                .badge(slot == 3 ? unread : 0)
                .tag(slot)
            }
        }
        .tint(role.ink)
        .alert(store.alert,isPresented:Binding(get:{ !store.alert.isEmpty },set:{ if !$0 { store.alert = "" } })) {
            Button("知道了") {}
        }
        .confirmationDialog("重置三个演示账号的全部本地记录？",isPresented:$reset,titleVisibility:.visible) {
            Button("重置演练",role:.destructive) {
                paths = Array(repeating:[],count:5)
                tab = 0
                store.reset()
            }
        }
        #if DEBUG && targetEnvironment(simulator)
        .task { await capturePreview() }
        #endif
    }

    @ViewBuilder func header(_ slot:Int) -> some View {
        WorkspaceBar(role:role,count:unread,logout:logout) { jump(3) }
        if slot != 0 {
            PageHeading(name:role.tabs[slot],note:subtitles[slot])
        }
    }
    var subtitles:[String] {
        ["",staff ? "跟进业务需求与合作安排。" : "查看需求与合作进展。",
         staff ? "统筹交付、复核与验收。" : "关注计划、成果与验收。",
         "业务协作与重要提醒，一处查看。","账号、业务身份与服务设置。"]
    }
    func jump(_ slot:Int) {
        paths[slot] = []
        filter = 0
        query = ""
        tab = slot
    }
    var live:Int {
        starts.filter { first($0).completed == false && store.book.stages[$0].state.contracted && store.book.stages[$0].state != .wait && store.book.stages[$0].state != .fund }.count
    }
    var starts:[Int] { [0,3] }
    func parts(_ start:Int) -> [WorkspacePhase] {
        phases.filter { $0.project == phases[start].project }
    }
    func first(_ start:Int) -> WorkspacePhase {
        let values = parts(start)
        return values.first(where:{ !$0.completed }) ?? values.last ?? phases[start]
    }
    func stamp(_ label:String) -> some View {
        Text(label).font(.headline).accessibilityAddTraits(.isHeader).padding(.top,7)
    }
    @ViewBuilder func overview(_ slot:Int) -> some View {
        DayWelcome(role:role,number:staff ? todo.count : live,
                   hint:staff ? (todo.isEmpty ? "暂无待办" : "优先处理交付审核") : "\(todo.count) 项需要你确认") {
            if staff { jump(2); filter = 1 } else { jump(2) }
        }
        QuickStrip {
            if staff {
                QuickTile(index:0,title:"交付审核",note:"成果与反馈",icon:"checklist") { jump(2); filter = 1 }
                QuickTile(index:1,title:"需求跟进",note:"查看需求",icon:"folder") { jump(1) }
                QuickTile(index:2,title:"合作安排",note:"查看分期",icon:"calendar") { paths[slot].append(3) }
            } else {
                QuickTile(index:0,title:"我的需求",note:"查看业务需求",icon:"doc.text") { jump(1) }
                QuickTile(index:1,title:"项目进度",note:"查看阶段成果",icon:"chart.bar") { jump(2) }
                QuickTile(index:2,title:"服务消息",note:"查看有解通知",icon:"ellipsis.bubble") { jump(3) }
            }
        }
        HStack {
            stamp(staff ? "优先办理" : "需要你确认")
            Spacer()
            Button("查看全部  ›") { jump(2); filter = 1 }.font(.footnote).frame(minHeight:44)
        }
        if todo.isEmpty { Text("当前没有待办").font(.footnote).foregroundStyle(Color.pageMuted).paper() }
        DoneSinks(todo + phases.filter(\.completed),isDone:\.completed,
                  style:DoneSinksStyle(muted:Color.pageMuted,doneTitle:"已完成",strikes:false)) { item in
            WorkspaceRow(role:role,title:item.label,detail:item.title,icon:item.completed ? "checkmark.circle" : "checklist",status:item.status) { paths[slot].append(item.id) }.padding(.vertical,4)
        }
        if !waiting.isEmpty {
            stamp("等他人处理")
            phaseRows(waiting,slot)
        }
        if staff {
            stamp("工作概览")
            MetricStrip(role:role,data:[("等待他人",waiting.count),("待我办理",todo.count),("已验收",phases.filter(\.completed).count)])
        } else {
            stamp("项目动态")
            summaryCard(0,slot)
        }
    }
    @ViewBuilder func phaseRows(_ rows:[WorkspacePhase],_ slot:Int) -> some View {
        ForEach(rows) { phase in
            WorkspaceRow(role:role,title:phase.label,detail:phase.title,
                         icon:phase.completed ? "checkmark.circle" : (phase.mine ? "checklist" : "clock"),
                         status:phase.status) { paths[slot].append(phase.id) }
        }
    }
    @ViewBuilder func requests(_ slot:Int) -> some View {
        MetricStrip(role:role,data:[("全部需求",starts.count),("待确认",phases[3].actions.contains(.agree) || store.book.stages[3].state == .pending ? 1 : 0),("在建",live)])
        DeskSearch(hint:"搜索需求或交付项",value:$demandSearch)
        let list = starts.reversed().filter { start in
            demandSearch.deskTrimmed.isEmpty || parts(start).contains { ($0.project + $0.title + $0.requirement).localizedCaseInsensitiveContains(demandSearch.deskTrimmed) }
        }
        if list.isEmpty { Button("未找到需求，清空搜索") { demandSearch = "" } }
        ForEach(list,id:\.self) { start in
            let phase = first(start)
            VStack(alignment:.leading,spacing:10) {
                HStack {
                    Text(phase.project).font(.headline)
                    Spacer()
                    StatusStamp(role:role,text:phase.status)
                }
                Text(start == 0 ? "核实经营报表字段，验证异常数据处理与人工复核。" : "核对采购单与入库单，明确差异处理规则。")
                    .font(.footnote).foregroundStyle(Color.pageMuted)
                ForEach(parts(start)) { item in
                    Text(item.title + " · " + item.requirement).font(.caption)
                }
                Button(start == 3 ? "查看合作安排 v\(store.book.version)  ›" : "查看本期进度  ›") {
                    paths[slot].append(start == 3 ? start : phase.id)
                }.font(.footnote.bold()).frame(minHeight:44)
            }.paper(16,21)
        }
    }
    func summaryCard(_ start:Int,_ slot:Int) -> some View {
        let phase = first(start)
        let list = parts(start)
        return ProgressTile(role:role,name:phase.project,note:phase.label + " · " + phase.title,
                            status:phase.status,done:list.filter(\.completed).count,total:list.count) {
            paths[slot].append(phase.id)
        }
    }
    var matches:[WorkspacePhase] {
        phases.filter { phase in
            let match = query.deskTrimmed.isEmpty || (phase.label + phase.title).localizedCaseInsensitiveContains(query.deskTrimmed)
            return match && (filter == 0 || (filter == 1 && phase.mine) || (filter == 2 && phase.completed))
        }
    }
    @ViewBuilder func projects(_ slot:Int) -> some View {
        let finished = starts.filter { first($0).completed }.count
        MetricStrip(role:role,data:[("全部项目",starts.count),("在建",live),("已完成",finished)])
        FilterBar(names:["全部","待我办理","已验收"],selection:$filter)
        DeskSearch(hint:"搜索项目或交付项",value:$query)
        if matches.isEmpty {
            Button("暂无匹配项目，清空条件") { query = ""; filter = 0 }
        }
        if filter == 0 && query.deskTrimmed.isEmpty {
            ForEach(starts,id:\.self) { start in summaryCard(start,slot) }
            stamp("分期交付")
        }
        phaseRows(matches,slot)
    }
    @ViewBuilder func messages(_ slot:Int) -> some View {
        FilterBar(names:["全部","未读 \(unread)","合作通知"],selection:$messageFilter)
        DeskSearch(hint:"搜索项目或通知",value:$messageSearch)
        let results = inbox.filter { item in
            let match = messageSearch.deskTrimmed.isEmpty || (item.title + phases[item.stage].label).localizedCaseInsensitiveContains(messageSearch.deskTrimmed)
            return match && (messageFilter == 0 || (messageFilter == 1 && !item.read) || (messageFilter == 2 && item.stage >= 3))
        }
        HStack {
            Text(messageFilter == 2 ? "采购对账 · 合作通知" : "近期通知").font(.headline)
            Spacer()
            Button("全部已读") {
                for n in store.book.workspaceNotices.indices where store.book.workspaceNotices[n].role == role {
                    store.book.workspaceNotices[n].read = true
                }
            }.font(.footnote).disabled(unread == 0).frame(minHeight:44)
        }
        if results.isEmpty { Text("没有符合条件的通知").font(.footnote).foregroundStyle(Color.pageMuted).paper() }
        ForEach(results) { notice in
            WorkspaceRow(role:role,title:notice.title,detail:phases[notice.stage].label,icon:notice.read ? "envelope.open" : "bell",status:notice.read ? "" : "未读") {
                if let n = store.book.workspaceNotices.firstIndex(where:{ $0.id == notice.id && $0.role == role }) {
                    store.book.workspaceNotices[n].read = true
                    paths[slot].append(notice.stage)
                }
            }
        }
    }
    @ViewBuilder var profile: some View {
        IdentityPanel(role:role,name:staff ? "有解运营" : "企业客户",info:session.email)
        stamp("工作身份")
        WorkspaceRow(role:role,title:role.area,detail:"切换登录账号",icon:"person",status:"",action:logout)
        stamp("业务管理")
        WorkspaceRow(role:role,title:staff ? "需求跟进" : "我的需求",detail:"查看需求与合作进度",icon:"briefcase",status:"") { jump(1) }
        WorkspaceRow(role:role,title:"合作安排",detail:"采购对账 · 分期计划",icon:"calendar",status:"") { paths[4].append(3) }
        WorkspaceRow(role:role,title:staff ? "交付审核" : "交付验收",detail:"本期成果与版本记录",icon:"checkmark.circle",status:"") { jump(2) }
        WorkspaceRow(role:role,title:"业务通知",detail:"重要消息与提醒",icon:"bell",status:unread > 0 ? "\(unread) 未读" : "") { jump(3) }
        stamp("账号设置")
        Button("切换账号",action:logout).buttonStyle(DeskActionStyle())
        Button("重置本机演练",role:.destructive) { reset = true }.frame(minHeight:44)
        Text("有解 0.10.3 · 演示项目保存在本机，重置将清除三方记录。").font(.footnote).foregroundStyle(.secondary)
    }
}


#if DEBUG && targetEnvironment(simulator)
extension RoleShell {
    @MainActor func capturePreview() async {
        guard ProcessInfo.processInfo.arguments.contains("-fieldGallery") else { return }
        var sample = FieldBook()
        sample.stages[1].draft = FieldDocument(body:"异常样例已复测，人工复核与系统判断一致。",file:"验证记录.pdf")
        let revision = sample.stages[1].revision
        _ = sample.submitStage(1,token:revision)
        if !staff {
            for action:WorkspaceAction in [.approve,.publish] {
                let phase = sample.workspace(.internalTeam)[1]
                _ = sample.handle(action,role:.internalTeam,phase:phase,text:"已完成异常数据核验，空值交由人工复核。")
            }
        }
        store.book = sample
        let dir = FileManager.default.urls(for:.documentDirectory,in:.userDomainMask)[0]
        do {
            for slot in 0...5 {
                if slot == 5 { tab = 2; paths[2] = [1] }
                else { tab = slot }
                try await Task.sleep(nanoseconds:2_000_000_000)
                let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap { $0.windows }
                guard let window = windows.first(where:{ $0.isKeyWindow }) else { return }
                let format = UIGraphicsImageRendererFormat()
                format.scale = 2
                let renderer = UIGraphicsImageRenderer(bounds:window.bounds,format:format)
                let data = renderer.pngData { _ in window.drawHierarchy(in:window.bounds,afterScreenUpdates:true) }
                let name = (staff ? "internal" : "enterprise") + "-\(slot).png"
                try data.write(to:dir.appendingPathComponent(name),options:.atomic)
            }
        } catch { print("Preview failed: \(error)") }
    }
}
#endif
