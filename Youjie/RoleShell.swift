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
    @State private var onlyUnread = false
    @State private var selectedDay = Date()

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
                        VStack(alignment:.leading,spacing:slot == 0 ? 0 : 19) {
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
                        .padding(.horizontal,18).padding(.bottom,110)
                    }
                    .background(Color.yjBackground.ignoresSafeArea())
                    .navigationBarHidden(true)
                    .navigationDestination(for:Int.self) { index in
                        PhaseRoom(store:store,role:role,index:index,logout:logout)
                    }
                }
                .toolbar(.hidden,for:.tabBar)
                .tag(slot)
            }
        }
        .overlay(alignment:.bottom) {
            FloatingTabBar(items:zip(role.tabs,role.tabIcons).map { (label:$0.0,icon:$0.1) },
                           selection:$tab,badgeCount:unread)
        }
        .tint(Color.yjBlue)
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

    func header(_ slot:Int) -> some View {
        AppHeader(title:role.tabs[slot],unread:unread) { tab = 3 }
    }

    // Short todo titles in the mockup's voice: verb + phase, e.g.
    // 审核报表验证 v3 / 验收报表验证企业版. Project and status move
    // to the subtitle.
    private func todoTitle(_ phase:WorkspacePhase) -> String {
        if phase.completed {
            return staff ? phase.title + "企业版转交" : phase.title + "验收"
        }
        switch phase.actions.first {
        case .approve: return "审核" + phase.title + (phase.records.isEmpty ? "" : " v\(phase.records.count)")
        case .approveTask: return "复核" + phase.title + "任务"
        case .publish: return "转交" + phase.title + "企业版"
        case .republish: return "重新转交" + phase.title + "企业版"
        case .relay: return "转达" + phase.title + "修改"
        case .reject: return "退回" + phase.title
        case .accept: return "验收" + phase.title + "企业版"
        case .change: return "提出" + phase.title + "修改"
        case .agree: return "确认" + phase.project + "合作安排"
        case .repeatTest: return "退回" + phase.title + "复测"
        case nil: return phase.project + phase.title
        }
    }

    private func todoTag(_ phase:WorkspacePhase) -> (String,YJTagTone) {
        if phase.mine {
            switch phase.actions.first {
            case .approve: return ("审核成果",.purple)
            case .accept: return ("待验收",.orange)
            case .agree: return ("待确认",.purple)
            default: return (staff ? "待我办理" : "待我处理",.orange)
            }
        }
        return (phase.status.contains("企业") ? "等企业确认" : "等他人",.gray)
    }

    private struct PhaseTodo: Identifiable {
        let phase: WorkspacePhase
        var id: Int { phase.id }
        var isDone: Bool { phase.completed }
    }

    private var homeStats: [(label:String,value:String,hot:Bool)] {
        if staff {
            let projects = Set(phases.filter { !$0.completed && !$0.locked }.map(\.project)).count
            return [("待我办理","\(todo.count)",true),
                    ("等他人处理","\(waiting.count)",false),
                    ("已超期","0",false),
                    ("进行中项目","\(projects)",false)]
        }
        let accept = phases.filter { $0.actions.contains(.accept) }.count
        let agree = phases.filter { $0.actions.contains(.agree) }.count
        return [("待我验收","\(accept)",true),
                ("待我确认","\(agree)",false),
                ("交付中","\(waiting.count)",false),
                ("已验收","\(phases.filter(\.completed).count)",false)]
    }

    @ViewBuilder func overview(_ slot:Int) -> some View {
        WeekStrip(selection:$selectedDay).padding(.top,18)
        StatRow(stats:homeStats).padding(.top,17)
        let items = (todo + waiting + phases.filter(\.completed)).map { PhaseTodo(phase:$0) }
        VStack(alignment:.leading,spacing:0) {
            PanelTitle(title:staff ? "今日待办" : "待我处理",more:staff ? "全部事项" : "全部需求") { tab = 1 }
            if items.isEmpty {
                Text("当前没有待办").font(.system(size:13)).foregroundStyle(Color.yjSecondary)
                    .padding(.vertical,13)
            } else {
                DoneSinks(items,isDone:\.isDone,
                          style:DoneSinksStyle(muted:Color.yjDoneGray,doneTitle:"已完成")) { item in
                    let tag = todoTag(item.phase)
                    Button { paths[slot].append(item.phase.id) } label: {
                        TodoCheckRow(title:todoTitle(item.phase),
                                     subtitle:item.phase.label + " · " + item.phase.status,
                                     tag:tag.0,tone:tag.1,finished:item.isDone)
                    }.buttonStyle(.plain)
                }
            }
        }.yjCard().padding(.top,13)
        if !staff { WeekBars().padding(.top,13) }
    }

    @ViewBuilder func requests(_ slot:Int) -> some View {
        Text(staff ? "负责的需求" : "我的需求").font(.title2.bold())
        ForEach([3,0],id:\.self) { start in
            let active = phases.first { $0.project == phases[start].project && !$0.completed } ?? phases[start]
            VStack(alignment:.leading,spacing:9) {
                Text(active.project).font(.headline)
                Text(start == 0 ? "核实经营报表字段，验证异常数据处理与人工复核。" : "核对采购单与入库单，明确差异处理规则。")
                    .font(.subheadline).foregroundStyle(.secondary)
                ForEach(phases.filter { $0.project == active.project },id:\.id) { phase in
                    Text(phase.title + " · " + phase.requirement).font(.footnote)
                }
                Button(start == 3 ? "查看合作安排 v\(store.book.version)" : "查看本期进度") {
                    paths[slot].append(start == 3 ? start : active.id)
                }.frame(minHeight:44)
            }
            Divider()
        }
    }

    @ViewBuilder func projects(_ slot:Int) -> some View {
        TextField("搜索项目或交付项",text:$query).padding(13)
            .background(Color.deskWash,in:RoundedRectangle(cornerRadius:12))
        Picker("状态",selection:$filter) {
            Text("全部").tag(0)
            Text("待我办理").tag(1)
            Text("已验收").tag(2)
        }.pickerStyle(.segmented)
        let results = phases.filter { phase in
            let match = query.deskTrimmed.isEmpty || (phase.label + phase.title).contains(query.deskTrimmed)
            return match && (filter == 0 || (filter == 1 ? phase.mine : phase.completed))
        }
        if results.isEmpty {
            Button("暂无匹配项目，清空条件") { query = ""; filter = 0 }
        }
        ForEach([0,3],id:\.self) { start in
            let name = phases[start].project
            group(name,results.filter { $0.project == name },slot)
        }
    }

    @ViewBuilder func group(_ heading:String,_ items:[WorkspacePhase],_ slot:Int) -> some View {
        if !items.isEmpty {
            VStack(alignment:.leading,spacing:0) {
                Text(heading).font(.headline).padding(.vertical,6)
                ForEach(items,id:\.id) { phase in
                    Button { paths[slot].append(phase.id) } label: {
                        HStack {
                            VStack(alignment:.leading,spacing:5) {
                                Text(heading == phase.project ? phase.title : phase.label).font(.body.weight(.medium))
                                Text(phase.status).font(.subheadline)
                                    .foregroundStyle(phase.mine ? Color.deskRed : Color.secondary)
                            }
                            Spacer()
                            Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
                        }.padding(.vertical,13).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    Divider()
                }
            }
        }
    }

    @ViewBuilder func messages(_ slot:Int) -> some View {
        HStack {
            Button(onlyUnread ? "查看全部" : "仅未读 \(unread)") { onlyUnread.toggle() }
            Spacer()
            Button("全部已读") {
                for n in store.book.workspaceNotices.indices where store.book.workspaceNotices[n].role == role {
                    store.book.workspaceNotices[n].read = true
                }
            }.disabled(unread == 0)
        }
        if onlyUnread && unread == 0 { Text("没有未读消息").foregroundStyle(.secondary) }
        ForEach(inbox.filter { !onlyUnread || !$0.read }) { notice in
            Button {
                if let n = store.book.workspaceNotices.firstIndex(where:{ $0.id == notice.id && $0.role == role }) {
                    store.book.workspaceNotices[n].read = true
                    paths[slot].append(notice.stage)
                }
            } label: {
                HStack(spacing:14) {
                    Image(systemName:notice.read ? "envelope.open" : "envelope.badge.fill").foregroundStyle(Color.deskBlue)
                    VStack(alignment:.leading,spacing:5) {
                        Text(notice.title).font(.body.weight(.medium))
                        Text(phases[notice.stage].label).font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName:"chevron.right").font(.caption)
                }.frame(minHeight:44).contentShape(Rectangle())
            }.buttonStyle(.plain)
            Divider()
        }
    }

    @ViewBuilder var profile: some View {
        Label(staff ? "项目运营" : "企业代表",systemImage:staff ? "person.crop.circle.badge.checkmark" : "building.2")
            .font(.title2.bold())
        Text(session.email).foregroundStyle(.secondary)
        Divider()
        Text(staff ? "负责项目的任务复核、成果审核和企业转交" : "本企业合作安排、交付材料与分期验收")
        if !staff {
            Button("查看采购对账合作安排") { paths[4].append(3) }
        }
        Button("切换账号",action:logout).buttonStyle(DeskActionStyle())
        Button("重置本机演练",role:.destructive) { reset = true }
        Text("有解 0.10.1 · 演示项目保存在本机，重置将清除三方记录。")
            .font(.footnote).foregroundStyle(.secondary)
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
