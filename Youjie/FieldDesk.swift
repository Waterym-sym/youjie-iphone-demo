import SwiftUI
import UniformTypeIdentifiers

extension Color {
    static let deskBlue = Color.fde(0x204fb8,night:0x96baff)
    static let deskRed = Color.fde(0xc44728,night:0xff9c80)
    static let deskPaper = Color.fde(0xfffefa,night:0x151618)
    static let deskWash = Color.fde(0xf1f2ef,night:0x26282b)
}
final class DeskSession: ObservableObject {
    @Published var book = FieldBook() {
        didSet { persist() }
    }
    private var fileURL: URL? {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-fieldGallery") { return nil }
        #endif
        return FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)
            .first?.appendingPathComponent("workspace-09.json")
    }
    private func persist() {
        guard let url = fileURL else { return }
        do {
            try FileManager.default.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true)
            try JSONEncoder().encode(book).write(to:url,options:[.atomic,.completeFileProtection])
        } catch {
            alert = "本机保存失败，请在退出前检查存储空间。"
        }
    }
    @Published var paths = Array(repeating:[DeskRoute](),count:5)
    @Published var tab = 0
    @Published var scoped: Int?
    @Published var memberPath = [DeskRoute]()
    @Published var simulator = false
    @Published var alert = ""
    @Published var generation = UUID()
    func push(_ route:DeskRoute) {
        if let i = scoped {
            guard route.index == i, DeskPage.scoped.contains(route.page) else { return }
            memberPath.append(route)
        } else { paths[tab].append(route) }
    }
    func pop() {
        if scoped != nil { if !memberPath.isEmpty { memberPath.removeLast() } }
        else if !paths[tab].isEmpty { paths[tab].removeLast() }
    }
    func home(_ slot:Int) {
        guard scoped == nil else { return }
        paths[slot] = []
        tab = slot
    }
    func clearNavigation() {
        alert = ""
        simulator = false
        paths = Array(repeating:[],count:5)
        memberPath = []
        scoped = nil
        tab = 0
        generation = UUID()
    }
    func reset() {
        clearNavigation()
        book = FieldBook()
    }
    init() {
        if let url = fileURL, FileManager.default.fileExists(atPath:url.path) {
            do {
                let restored = try JSONDecoder().decode(FieldBook.self,from:Data(contentsOf:url))
                if restored.stages.map(\.id) == [0,1,2,3,4] { book = restored }
            } catch { alert = "无法恢复本机演练记录。" }
        }
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        let flags = ["today","offer","project","messages","profile"]
        tab = flags.firstIndex { args.contains("-" + $0) } ?? 0
        for page in DeskPage.allCases where !DeskPage.roots.contains(page) && args.contains("-page-\(page)") {
            if page == .qa {
                book.stages[1].step = .doing
                book.stages[1].qa = [1,-1,1]
            }
            paths[2] = [DeskRoute(page:page)]
            tab = 2
        }
        #endif
    }
}

struct FieldEntry: View {
    @StateObject private var workspace = DeskSession()
    @State var session: DemoSession?
    func logout() {
        session = nil
        workspace.clearNavigation()
    }
    init() {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        // Preview launches can skip login straight into a role.
        if args.contains("-internal") {
            _session = State(initialValue: DemoSession(role: .internalTeam, email: "internal@youjie.demo"))
        } else if args.contains("-enterprise") {
            _session = State(initialValue: DemoSession(role: .enterprise, email: "enterprise@youjie.demo"))
        } else if args.contains(where: { $0.hasPrefix("-page-") || ["-today","-offer","-project","-messages","-profile"].contains($0) }) {
            _session = State(initialValue: DemoAccount.phoneSession)
        }
        #endif
    }
    var body: some View {
        if let session {
            if session.role == .fde {
                FieldTabs(session:workspace,logout:logout)
            } else {
                RoleShell(session:session,store:workspace,logout:logout)
            }
        } else {
            LoginView { session = $0 }
        }
    }
}
struct FieldTabs: View {
    @ObservedObject var session: DeskSession
    let logout: () -> Void
    let icons = ["calendar","paperplane","folder","bubble.left","person"]
    var body: some View {
        Group {
            if let i = session.scoped {
                NavigationStack(path:$session.memberPath) {
                    screen(DeskRoute(page:.work,index:i))
                        .navigationDestination(for:DeskRoute.self) { screen($0) }
                        .toolbar {
                            ToolbarItem(placement:.navigationBarLeading) {
                                Button("返回负责人") { session.scoped = nil; session.memberPath = [] }
                            }
                        }
                }
            } else {
                TabView(selection:$session.tab) {
                    ForEach(0..<5,id:\.self) { t in
                        NavigationStack(path:$session.paths[t]) {
                            screen(DeskRoute(page:DeskPage.roots[t]))
                                .navigationDestination(for:DeskRoute.self) { screen($0) }
                        }
                        .toolbar(.hidden,for:.tabBar)
                        .tag(t)
                    }
                }
            }
        }
        .overlay(alignment:.bottom) {
            if session.scoped == nil {
                FloatingTabBar(items:zip(DeskPage.roots.map(\.rawValue),icons).map { (label:$0.0,icon:$0.1) },
                               selection:$session.tab,badgeCount:session.book.unread)
            }
        }
        .id(session.generation)
        #if DEBUG && targetEnvironment(simulator)
        .task { await FieldPreviews.capture(session) }
        #endif
        .tint(Color.deskBlue)
        .transaction { if session.book.reduce { $0.disablesAnimations = true } }
        .sheet(isPresented:$session.simulator) { FieldSimulator(s:session) }
        .alert(session.alert,isPresented:Binding(get:{!session.alert.isEmpty},set:{if !$0 { session.alert = "" }})) { Button("知道了") {} }
    }
    func screen(_ route:DeskRoute) -> some View { DeskScreen(s:session,r:route,logout:logout) }
}

// A line drawing of the site. The geometry adapts to the available width.
struct SiteElevation: View {
    var body: some View {
        Canvas { ctx, size in
            let k = size.width / 350
            ctx.scaleBy(x:k,y:k)
            func line(_ points:[CGPoint],_ width:CGFloat = 0.7,_ fill:Color? = nil) {
                var path = Path()
                path.addLines(points)
                if let c = fill { path.closeSubpath(); ctx.fill(path,with:.color(c)) }
                ctx.stroke(path,with:.color(.deskBlue),lineWidth:width)
            }
            func pt(_ x:CGFloat,_ y:CGFloat) -> CGPoint { CGPoint(x:x,y:y) }
            func block(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ d:CGFloat) {
                let rise = d * 0.45
                line([pt(x,y),pt(x+d,y-rise),pt(x+d+w,y-rise),pt(x+w,y)],0.8,.deskPaper)
                line([pt(x+w,y),pt(x+w+d,y-rise),pt(x+w+d,y+h-rise),pt(x+w,y+h)],0.8,.deskBlue.opacity(0.15))
                line([pt(x,y),pt(x+w,y),pt(x+w,y+h),pt(x,y+h)],1,.deskPaper)
                for i in stride(from:CGFloat(6),to:w-3,by:5) {
                    line([pt(x+i,y+4),pt(x+i,y+h-4)],0.45)
                }
                for j in stride(from:CGFloat(9),to:h-3,by:9) {
                    line([pt(x+w,y+j),pt(x+w+d,y+j-rise)],0.6)
                    line([pt(x,y+j),pt(x+w,y+j)],0.7)
                }
            }
            ctx.fill(Path(ellipseIn:CGRect(x:256,y:8,width:30,height:30)),with:.color(.deskRed))
            for j in 0..<5 { let y = CGFloat(68+j*4); line([pt(0,y),pt(350,y)],0.35) }
            block(188,25,38,45,21)
            block(250,46,66,25,22)
            block(72,48,64,25,16)
            block(140,37,34,41,18)
            block(178,55,83,26,22)
            block(31,64,58,16,12)
            for x:CGFloat in [13,22,98,113,122,282,292,335] {
                line([pt(x,81),pt(x,55)],0.9)
                line([pt(x-3,73),pt(x,53),pt(x+3,73)],0.7,.deskBlue)
            }
        }.aspectRatio(350/88,contentMode:.fit).accessibilityHidden(true)
    }
}
struct DeskActionStyle: ButtonStyle {
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.font(.headline).frame(maxWidth:.infinity,minHeight:50)
            .foregroundStyle(.white).background(Color.fde(0x204fb8),in:RoundedRectangle(cornerRadius:14))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct DeskScreen: View {
    @ObservedObject var s: DeskSession
    let r: DeskRoute
    let logout: () -> Void
    @State var a = ""
    @State var b = ""
    @State var c = ""
    @State var query = ""
    @State var flag = false
    @State var pick = 0
    @State var day = 23
    @State var reason = 0
    @State var roleIndex = 0
    @State var checks = Set<Int>()
    @State var confirm = false
    @State var importing = false
    @State var initialized = false
    @State var selectedDay = Date()
    var m: FieldBook { s.book }
    var i: Int { r.page == .project ? m.selected : r.index }
    var p: FieldStage { m.stages[i] }
    var who: Int { s.scoped == nil ? 0 : p.owner }
    var working: Bool { p.state.active && p.step == .doing && p.owner == who }
    var context: String { "\(p.label) / \(p.title)" }
    var main: Bool { DeskPage.roots.contains(r.page) }
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:r.page == .today && main ? 0 : 18) {
                if main { head }
                content
            }
            .frame(maxWidth:550,alignment:.leading).padding(.horizontal,18).padding(.top,10).padding(.bottom,110)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.yjBackground.ignoresSafeArea())
        .navigationTitle(main ? "" : r.page.rawValue)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(main ? .hidden : .visible,for:.navigationBar)
        .toolbar {
            if !main && s.scoped == nil {
                ToolbarItem(placement:.navigationBarTrailing) { Button("切换账号",action:logout).font(.subheadline) }
            }
        }
        .onAppear {
            guard !initialized else { return }
            initialized = true
            switch r.page {
            case .terms,.agree,.decline: pick = r.item >= 0 ? r.item : m.version
            case .assign: pick = p.owner; a = p.instruction.isEmpty ? p.standard : p.instruction
            case .edit: a = m.city; b = m.skills
            case .calendar: checks = m.available
            case .write: pick = i; if m.notes.indices.contains(r.item) { a = m.notes[r.item] }
            case .check: a = p.revision
            case .repair: pick = max(0,r.item)
            case .release: a = p.training; if !a.isEmpty { checks = [0,1,2] }
            default: break
            }
        }
        .fileImporter(isPresented:$importing,allowedContentTypes:[.data]) { result in
            do {
                let url = try result.get()
                let granted = url.startAccessingSecurityScopedResource()
                defer { if granted { url.stopAccessingSecurityScopedResource() } }
                let file = try FileHandle(forReadingFrom:url)
                defer { try? file.close() }
                guard try file.seekToEnd() > 0 else { s.alert = "文件为空，请重新选择。"; return }
                s.book.stages[i].draft.file = url.lastPathComponent
            } catch { s.alert = "无法读取文件，请重新选择。" }
        }
        .confirmationDialog(r.page == .check ? "将成果交给有解审核？" : "重置三个演示账号的全部本地记录？",isPresented:$confirm,titleVisibility:.visible) {
            if r.page == .check { Button("确认提交") { send() } }
            else { Button("重置演练",role:.destructive) { s.reset() } }
            Button("取消",role:.cancel) {}
        }
    }
    @ViewBuilder var content: some View {
        switch r.page {
        case .today,.tasks,.agenda,.logs,.write,.note,.deskwork: todayPages
        case .offer,.terms,.agree,.decline,.response,.rules,.leads,.visit,.diagnose: offerPages
        case .project,.projects,.phase,.compare,.editor,.check,.result,.versions,.version,.track,.risk,.risks,.archive: projectPages
        case .bench,.work,.assign,.survey,.journal,.qa,.fix,.release,.tickets,.ticket,.repair: workPages
        case .msg,.event,.topics,.thread: messagePages
        case .me,.profile,.edit,.proof,.calendar,.money,.bill,.settings,.team,.access,.dispute: accountPages
        }
    }
    var head: some View {
        VStack(alignment:.leading,spacing:2) {
            AppHeader(title:r.page.rawValue,unread:m.unread) { s.home(3) }
            if r.page != .today {
                HStack(spacing:4) {
                    if r.page == .project { tool("magnifyingglass","全部项目") { go(.projects) } }
                    if r.page == .offer { tool("questionmark.circle","派单说明") { go(.rules) } }
                    if r.page == .me { tool("gearshape","偏好设置") { go(.settings) } }
                    Spacer()
                }
            }
        }
    }
    func tool(_ icon:String,_ text:String,_ action:@escaping ()->Void) -> some View {
        Button(action:action) { Image(systemName:icon).frame(width:44,height:44) }
            .accessibilityLabel(text).foregroundStyle(.primary)
    }
    func go(_ page:DeskPage,_ index:Int? = nil,_ item:Int = -1) {
        s.push(DeskRoute(page:page,index:index ?? i,item:item))
    }
    func title(_ text:String) -> some View {
        Text(text).font(.title2.bold()).accessibilityAddTraits(.isHeader)
    }
    func small(_ text:String) -> some View {
        Text(text).font(.subheadline).foregroundStyle(.secondary).lineSpacing(4).fixedSize(horizontal:false,vertical:true)
    }
    func tag(_ text:String,_ red:Bool = false) -> some View {
        Text(text).font(.subheadline.weight(.medium)).monospacedDigit().foregroundStyle(red ? Color.deskRed : Color.deskBlue)
    }
    func group(_ name:String,_ link:String = "",_ action:@escaping ()->Void = {}) -> some View {
        HStack {
            Text(name).font(.headline).accessibilityAddTraits(.isHeader)
            Spacer()
            if !link.isEmpty { Button(link,action:action).font(.subheadline).frame(minHeight:44) }
        }.padding(.top,4)
    }
    func line(_ label:String,_ text:String) -> some View {
        HStack(alignment:.firstTextBaseline) {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(text).multilineTextAlignment(.trailing).monospacedDigit()
        }.font(.subheadline).frame(minHeight:27)
    }
    func row(_ name:String,_ sub:String = "",_ icon:String = "",_ side:String = "",_ action:@escaping ()->Void) -> some View {
        Button(action:action) {
            HStack(spacing:14) {
                if !icon.isEmpty { Image(systemName:icon).font(.body).frame(width:23).foregroundStyle(Color.deskBlue) }
                VStack(alignment:.leading,spacing:5) {
                    Text(name).font(.body.weight(.medium))
                    if !sub.isEmpty { small(sub) }
                }
                Spacer(minLength:0)
                if !side.isEmpty { tag(side) }
                Image(systemName:"chevron.right").font(.caption.weight(.medium)).foregroundStyle(.tertiary)
            }.multilineTextAlignment(.leading).frame(minHeight:44).padding(.vertical,9).contentShape(Rectangle())
                .overlay(alignment:.bottom) { Rectangle().fill(Color(uiColor:.separator)).frame(height:0.5) }
        }.buttonStyle(.plain)
    }
    func primary(_ text:String,_ action:@escaping ()->Void) -> some View {
        Button(text,action:action).buttonStyle(DeskActionStyle())
    }
    func alt(_ text:String,_ action:@escaping ()->Void) -> some View {
        Button(text,action:action).frame(maxWidth:.infinity,minHeight:44)
    }
    func input(_ label:String,_ hint:String,_ value:Binding<String>,_ lines:Int = 2) -> some View {
        VStack(alignment:.leading,spacing:10) {
            Text(label).font(.subheadline.weight(.medium))
            TextField(hint,text:value,axis:.vertical).lineLimit(lines...10).padding(14)
                .background(Color.deskWash,in:RoundedRectangle(cornerRadius:11))
        }
    }
    func choose(_ names:[String],_ binding:Binding<Int>) -> some View {
        Picker("筛选",selection:binding) {
            ForEach(names.indices,id:\.self) { n in Text(names[n]).tag(n) }
        }.pickerStyle(.segmented)
    }
    func tick(_ text:String,_ binding:Binding<Bool>) -> some View {
        Button { binding.wrappedValue.toggle() } label: {
            HStack(spacing:12) {
                Image(systemName:binding.wrappedValue ? "checkmark.circle.fill" : "circle")
                    .font(.title3).foregroundStyle(binding.wrappedValue ? Color.deskBlue : .secondary)
                Text(text).font(.body).multilineTextAlignment(.leading).foregroundStyle(.primary)
            }.frame(minHeight:44)
        }.buttonStyle(.plain).accessibilityValue(binding.wrappedValue ? "已选" : "未选")
    }
    func checked(_ n:Int) -> Binding<Bool> {
        Binding(get:{checks.contains(n)},set:{if $0 { checks.insert(n) } else { checks.remove(n) }})
    }
    func valid(_ values:String...) -> Bool {
        if values.contains(where:{$0.deskTrimmed.isEmpty}) { s.alert = "请补齐以上内容。"; return false }
        return true
    }
}
