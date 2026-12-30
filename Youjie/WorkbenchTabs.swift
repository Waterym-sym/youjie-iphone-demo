import SwiftUI

#if DEBUG && targetEnvironment(simulator)
func workbenchFixtureLoaded(_ screen:String) {
    guard ProcessInfo.processInfo.arguments.contains("-wbFixture") else { return }
    let marker = URL.documentsDirectory.appendingPathComponent("ready-" + screen)
    try? Data("ok".utf8).write(to:marker,options:.atomic)
}
#endif

enum WBDate {
    static func format(_ raw:String?) -> String {
        guard let raw, !raw.isEmpty else { return "" }
        if raw.count == 10 { return raw }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime,.withFractionalSeconds]
        guard let value = iso.date(from:raw) ?? ISO8601DateFormatter().date(from:raw) else { return "" }
        return shanghai(value,"yyyy-MM-dd HH:mm")
    }
    static func shanghai(_ date:Date,_ pattern:String)->String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"zh_CN")
        f.timeZone = TimeZone(identifier:"Asia/Shanghai")
        f.dateFormat = pattern
        return f.string(from:date)
    }
}
struct WBRoute:Hashable {
    let item:WBLocation
    var isMessage = false
}
struct WBTabs:View {
    @ObservedObject var session:WBSession
    @State private var tab = 0
    @State private var paths = Array(repeating:[WBRoute](),count:5)
    @State private var unread:Int?
    private var role: AppRole { session.theme }
    private var titles:[String] { ["今日",session.manage ? "需求" : "业务","项目","消息","我的"] }
    var body:some View {
        TabView(selection:$tab) {
            ForEach(0..<5,id:\.self) { index in
                NavigationStack(path:$paths[index]) {
                    WBListScreen(slot:index,name:titles[index],tab:$tab,path:$paths[index],unread:$unread)
                        .navigationDestination(for:WBRoute.self) { route in
                            WBDetailScreen(route:route)
                        }
                }
                .tabItem { Label(titles[index],systemImage:["calendar","doc.text","folder","bubble.left","person"][index]) }
                .badge(index == 3 ? (unread ?? 0) : 0)
                .tag(index)
            }
        }.tint(role.ink)
        .task(id:tab) {
            do {
                let result = try await session.api.list(view:"messages",manage:false,page:1,filter:"unread")
                if !Task.isCancelled { unread = result.totalDocs }
            } catch {
                if !Task.isCancelled { unread = nil; _ = session.failure(error) }
            }
        }
        #if DEBUG && targetEnvironment(simulator)
        .task {
            guard ProcessInfo.processInfo.arguments.contains("-wbFixture") else { return }
            try? await Task.sleep(for:.seconds(4))
            if let n = Int(ProcessInfo.processInfo.environment["WB_TAB"] ?? "") , (0...4).contains(n) { tab = n }
            if ProcessInfo.processInfo.arguments.contains("-wbDetail") {
                paths[0] = [WBRoute(item:WBLocation(kind:"projects",id:7,manage:session.manage))]
            }
        }
        #endif
    }
}

struct WBProblem:View {
    let text:String
    let retry:()->Void
    var body:some View {
        VStack(alignment:.leading,spacing:8) {
            Label("未能读取",systemImage:"exclamationmark.circle").font(.headline)
            Text(text).font(.subheadline).foregroundStyle(Color.pageMuted)
            Button("重新加载",action:retry).frame(minHeight:44)
        }.paper()
    }
}

private struct WBListScreen:View {
    @EnvironmentObject private var session:WBSession
    let slot:Int
    let name:String
    @Binding var tab:Int
    @Binding var path:[WBRoute]
    @Binding var unread:Int?
    @State private var tasks:WBPage<WBTodo>?
    @State private var records:WBPage<WBRecord>?
    @State private var query = ""
    @State private var filter = 0
    @State private var page = 1
    @State private var busy = true
    @State private var issue = ""
    @State private var operation = UUID()
    @State private var retry = 0
    @State private var synced:Date?
    @State private var leaving = false
    private var role:AppRole { session.theme }
    private var manage:Bool { session.manage }
    private var key:String { "\(tab)-\(slot)-\(page)-\(filter)-\(retry)-\(query)" }
    private var dispatch:Bool { slot == 1 && !manage && filter == 1 }
    private var view:String {
        if dispatch || slot == 2 { return "projects" }
        if slot == 1 { return manage ? "demands" : "submissions" }
        return "messages"
    }
    private var filterCode:String {
        if dispatch { return "assignments" }
        if slot == 2 && !manage { return ["","fde","enterprise"][filter] }
        if slot == 3 && filter == 1 { return "unread" }
        return ""
    }
    private var filterNames:[String] {
        if slot == 1 && !manage { return ["我的需求","待确认派单"] }
        if slot == 2 && !manage { return ["全部","我承接的","我委托的"] }
        if slot == 3 { return ["全部","未读"] }
        return []
    }
    private var subtitle:String {
        switch slot {
        case 1: return manage ? "授权范围内的需求登记" : "已登记需求与本方待启动的合作安排"
        case 2: return "项目进度、分期交接和历史版本"
        case 3: return "账号通知 · 打开时重新检查访问权限"
        default: return "工作身份与连接设置"
        }
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:14) {
                header
                if slot > 0 { PageHeading(name:name,note:subtitle) }
                if slot == 4 { profile }
                else {
                    if slot != 0 {
                        if !filterNames.isEmpty { FilterBar(names:filterNames,selection:$filter) }
                        DeskSearch(hint:"搜索" + name,value:$query)
                    }
                    if busy { ProgressView("正在同步").frame(maxWidth:.infinity,minHeight:130) }
                    else if !issue.isEmpty { WBProblem(text:issue) { retry += 1 } }
                    else if let tasks { today(tasks) }
                    else if let records { list(records) }
                }
                if let synced, !busy && issue.isEmpty && slot != 4 {
                    Text("同步于 " + WBDate.shanghai(synced,"HH:mm:ss") + " · 下拉刷新")
                        .font(.caption).foregroundStyle(Color.pageMuted)
                }
            }.frame(maxWidth:550,alignment:.leading).padding(.horizontal,18).padding(.top,8).padding(.bottom,36)
        }
        .background(role.canvas.ignoresSafeArea())
        .toolbar(.hidden,for:.navigationBar)
        .scrollDismissesKeyboard(.interactively)
        .onChange(of:query) { _,_ in page = 1 }
        .onChange(of:filter) { _,_ in page = 1 }
        .task(id:key) { if slot == tab { await load(debounce:!query.isEmpty) } }
        .refreshable { await load(debounce:false) }
        .confirmationDialog("退出工作台并清除本机会话？",isPresented:$leaving,titleVisibility:.visible) {
            Button("退出登录",role:.destructive) { session.terminate() }
            Button("取消",role:.cancel) {}
        }
    }
    var header:some View {
        HStack {
            Menu {
                if session.context.staff {
                    Button(manage ? "切换到个人工作区" : "切换到管理工作区") { session.switchArea() }
                }
                Button("账号信息") { tab = 4 }
                Button("退出登录",role:.destructive) { leaving = true }
            } label:{
                HStack {
                    Text(role.mark).font(.footnote.bold()).frame(width:24,height:24).background(role.mist,in:RoundedRectangle(cornerRadius:8))
                    Text(session.title).font(.footnote.bold())
                    Image(systemName:"chevron.down").font(.caption2)
                }.padding(.horizontal,12).frame(minHeight:44).modifier(FDEGlass())
            }
            Spacer()
            Button { if slot == 3 { retry += 1 } else { tab = 3 } } label:{
                Image(systemName:"bell").frame(width:44,height:44).modifier(FDEGlass())
                    .overlay(alignment:.topTrailing) {
                        if (unread ?? 0) > 0 { Circle().fill(.orange).frame(width:8,height:8).padding(7) }
                    }
            }.accessibilityLabel("消息")
        }.foregroundStyle(Color.pageInk)
    }
    @ViewBuilder var profile:some View {
        IdentityPanel(role:role,name:session.context.user.name,info:session.title)
        if !issue.isEmpty { WBProblem(text:issue) { retry += 1 } }
        if session.context.staff {
            WorkspaceRow(role:role,title:manage ? "切换到个人工作区" : "切换到管理工作区",detail:"重新加载对应权限下的项目",icon:"arrow.left.arrow.right",status:"") { session.switchArea() }
        }
        VStack(alignment:.leading,spacing:10) {
            Text("当前连接").font(.headline)
            Text(session.api.base.host ?? "").font(.callout)
            Text("手机仅查看。需要办理、提交材料或确认时，请在网页工作台操作。网页可能需要单独登录。")
                .font(.footnote).foregroundStyle(Color.pageMuted)
            Link("打开网页版工作台",destination:WorkbenchAPI.origin.appendingPathComponent("workspace")).frame(minHeight:44)
        }.paper()
        Button("退出登录",role:.destructive) { leaving = true }.frame(maxWidth:.infinity,minHeight:48)
        Text("有解 0.11.0 · 时间按上海时区显示").font(.caption).foregroundStyle(Color.pageMuted)
    }
    @ViewBuilder func today(_ result:WBPage<WBTodo>)->some View {
        VStack(alignment:.leading,spacing:8) {
            Text(WBDate.shanghai(Date(),"M月d日 · EEEE")).font(.caption.bold()).foregroundStyle(role.ink)
            Text(role.greeting).font(.title.weight(.heavy))
            Text(session.context.user.name).font(.subheadline).foregroundStyle(Color.pageMuted)
            HStack {
                VStack(alignment:.leading) {
                    Text(String(format:"%02d",result.totalDocs)).font(.system(size:56,weight:.heavy,design:.rounded)).minimumScaleFactor(0.6)
                    Text("待我办理").font(.subheadline.bold()).foregroundStyle(role.ink)
                }
                Spacer()
                Image(role.scene).resizable().scaledToFit().frame(maxWidth:176,maxHeight:144).accessibilityHidden(true)
            }
        }
        QuickStrip {
            QuickTile(index:0,title:manage ? "需求跟进":"我的业务",note:manage ? "登记与反馈":"需求与派单",icon:"doc.text") { tab = 1 }
            QuickTile(index:1,title:"项目进度",note:"查看交付",icon:"folder") { tab = 2 }
            QuickTile(index:2,title:"业务通知",note:unread.map { "\($0) 条未读" } ?? "查看消息",icon:"bell") { tab = 3 }
        }
        Text("当前待办").font(.headline).padding(.top,6)
        if result.docs.isEmpty { empty("目前没有需要你办理的事项") }
        ForEach(result.docs,id:\.key) { item in
            let date = WBDate.format(item.dueAt)
            let detail = [item.phase,item.actionLabel,date.isEmpty ? nil : date].compactMap { $0 }.joined(separator:" · ")
            WorkspaceRow(role:role,title:item.title,detail:detail,icon:"checklist",status:item.overdue == true ? "已超期" : "") {
                path.append(WBRoute(item:WBLocation(kind:item.kind,id:item.id,manage:manage,node:item.nodeKey)))
            }
        }
        pager(result.totalPages)
    }
    func empty(_ text:String) -> some View {
        VStack(alignment:.leading,spacing:6) {
            Text(text).font(.subheadline).foregroundStyle(Color.pageMuted)
            if !query.isEmpty || filter != 0 {
                Button("清空筛选") { query = ""; filter = 0 }.frame(minHeight:44)
            }
        }.paper()
    }
    @ViewBuilder func list(_ result:WBPage<WBRecord>)->some View {
        Text("共 \(result.totalDocs) 条").font(.caption).foregroundStyle(Color.pageMuted)
        if result.docs.isEmpty { empty(query.isEmpty ? "当前没有符合条件的记录" : "未找到匹配记录") }
        ForEach(result.docs,id:\.id) { item in
            Button {
                path.append(WBRoute(item:WBLocation(kind:item.kind,id:item.id,manage:manage),isMessage:slot == 3))
            } label:{
                VStack(alignment:.leading,spacing:9) {
                    HStack {
                        Text(item.title).font(.headline)
                        Spacer()
                        StatusStamp(role:role,text:item.stateLabel,warn:item.status == "unread")
                    }
                    let detail = [item.number,item.roleLabel,item.turnLabel].compactMap { $0 }.joined(separator:" · ")
                    if !detail.isEmpty { Text(detail).font(.caption).foregroundStyle(role.ink) }
                    if let text = item.summary ?? item.nextStep, !text.isEmpty {
                        Text(text).font(.footnote).foregroundStyle(Color.pageMuted).lineLimit(4)
                    }
                    Text(WBDate.format(item.dueAt ?? item.updatedAt)).font(.caption).foregroundStyle(Color.pageMuted)
                }.multilineTextAlignment(.leading).paper(15,20).contentShape(Rectangle())
            }.buttonStyle(.plain)
        }
        pager(result.totalPages)
    }
    @ViewBuilder func pager(_ pages:Int)->some View {
        if pages > 1 || page > 1 {
            HStack {
                Button("上一页") { page -= 1 }.disabled(page <= 1)
                Spacer()
                Text("\(page) / \(max(1,pages))").monospacedDigit()
                Spacer()
                Button("下一页") { page += 1 }.disabled(page >= pages)
            }.frame(minHeight:44)
        }
    }
    @MainActor func load(debounce:Bool) async {
        let token = UUID()
        operation = token
        tasks = nil; records = nil; issue = ""; busy = true
        defer { if operation == token { busy = false } }
        do {
            if debounce { try await Task.sleep(for:.milliseconds(350)) }
            try await session.validate()
            guard operation == token else { return }
            if slot == 0 {
                let result = try await session.api.overview(manage:manage,page:page)
                guard operation == token else { return }
                tasks = result
            } else if slot != 4 {
                let result = try await session.api.list(view:view,manage:slot == 3 ? false : manage,page:page,search:query,filter:filterCode)
                guard operation == token else { return }
                records = result
            }
            synced = Date()
            #if DEBUG && targetEnvironment(simulator)
            workbenchFixtureLoaded("tab-\(slot)")
            #endif
        } catch {
            if operation == token && !Task.isCancelled { issue = session.failure(error) }
        }
    }
}
