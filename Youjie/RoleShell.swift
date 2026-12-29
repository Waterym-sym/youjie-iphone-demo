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
                        VStack(alignment:.leading,spacing:19) {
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
                        .padding(.horizontal,21).padding(.bottom,40)
                    }
                    .background(Color.deskPaper.ignoresSafeArea())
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
        .tint(Color.deskBlue)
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
        HStack {
            Text(role.tabs[slot]).font(.largeTitle.bold())
            Spacer()
            Button("切换账号",action:logout).font(.subheadline.weight(.medium))
                .frame(minWidth:82,minHeight:44).modifier(FDEGlass())
        }.padding(.top,10)
    }

    @ViewBuilder func overview(_ slot:Int) -> some View {
        let focus = todo.first ?? waiting.first
        if let phase = focus {
            VStack(alignment:.leading,spacing:10) {
                Label(staff ? "有解运营" : "企业代表",systemImage:staff ? "checklist" : "building.2")
                    .font(.subheadline.weight(.medium)).foregroundStyle(Color.deskBlue)
                Text(phase.status).font(.title.bold())
                Text(phase.label + " · " + phase.title).font(.headline)
                Text(phase.requirement).font(.subheadline).foregroundStyle(.secondary)
                if !staff { SiteElevation() }
                Button(phase.mine ? "去办理" : "查看进度") { paths[slot].append(phase.id) }
                    .buttonStyle(DeskActionStyle())
            }
        }
        if todo.count > 1 { group("其他待办",Array(todo.dropFirst()),slot) }
        if todo.isEmpty { Label("当前没有待办",systemImage:"checkmark.circle").foregroundStyle(.secondary) }
        let remaining = waiting.filter { $0.id != focus?.id }
        if !remaining.isEmpty { group("等他人处理",remaining,slot) }
        group("已验收",phases.filter(\.completed),slot)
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
        Text("有解 0.9.0 · 演示项目保存在本机，重置将清除三方记录。")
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
