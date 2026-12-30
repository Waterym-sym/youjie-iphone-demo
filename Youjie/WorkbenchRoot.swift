import SwiftUI

@MainActor final class WBSession: ObservableObject {
    let api: WorkbenchAPI
    @Published private(set) var context: WBContext
    @Published private(set) var manage: Bool
    @Published private(set) var revision = UUID()
    let end: (String)->Void
    private var ended = false
    var theme:AppRole { manage ? .internalTeam : (context.hasFdeProfile ? .fde : .enterprise) }
    var title:String { manage ? (context.user.role == "admin" ? "管理工作区" : "运营工作区") : "个人工作区" }
    init(_ service:WorkbenchAPI,_ identity:WBContext,end:@escaping (String)->Void) {
        api = service
        context = identity
        manage = identity.staff
        self.end = end
    }
    func switchArea() {
        guard context.staff else { return }
        manage.toggle()
        revision = UUID()
    }
    func failure(_ error:Error) -> String {
        if let issue = error as? WBFailure {
            if issue == .expired { terminate(issue.localizedDescription) }
            return issue.localizedDescription
        }
        return "无法连接工作台，请检查网络后重试。"
    }
    func terminate(_ message:String = "") {
        guard !ended else { return }
        ended = true
        let service = api
        end(message)
        Task { await service.logout() }
    }
    func validate() async throws {
        let fresh = try await api.context(id:context.user.id)
        try Task.checkCancellation()
        if fresh != context {
            context = fresh
            manage = manage && fresh.staff
            revision = UUID()
        }
    }
}

struct WorkbenchEntry: View {
    let demoLogin: (DemoSession)->Void
    @State private var demo = false
    @State private var online: WBSession?
    @State private var notice = ""
    @State private var sessionID = UUID()
    var body:some View {
        if let online {
            WBSignedIn(session:online)
        } else if demo {
            LoginView(backToOnline:{ demo = false },onAuthenticated:demoLogin)
        } else {
            WBLogin(notice:notice,preview:{ demo = true; notice = "" }) { api,profile in
                let id = UUID()
                sessionID = id
                online = WBSession(api,profile) { message in
                    guard sessionID == id else { return }
                    notice = message
                    online = nil
                }
            }
        }
    }
}
private struct WBLogin:View {
    let notice:String
    let preview:()->Void
    let ready:(WorkbenchAPI,WBContext)->Void
    @State private var email = ""
    @State private var password = ""
    @State private var busy = false
    @State private var warning = ""
    @FocusState private var focus:Int?
    var body:some View {
        GeometryReader { geo in
            let w = min(geo.size.width,470)
            ScrollView {
                VStack(spacing:0) {
                    BrandBanner(width:w,safeTop:geo.safeAreaInsets.top)
                    VStack(alignment:.leading,spacing:16) {
                        Label("有解工作台",systemImage:"lock.shield").font(.title2.bold())
                        Text("使用工作台邮箱账号登录，查看你的项目与待办。").font(.footnote).foregroundStyle(Color.pageMuted)
                        field("envelope") {
                            TextField("工作邮箱",text:$email).keyboardType(.emailAddress).textContentType(.username)
                                .focused($focus,equals:1).submitLabel(.next).onSubmit { focus = 2 }
                        }
                        field("lock") {
                            SecureField("密码",text:$password).textContentType(.password).focused($focus,equals:2)
                                .submitLabel(.go).onSubmit(start)
                        }
                        if !warning.isEmpty || !notice.isEmpty {
                            Text(warning.isEmpty ? notice : warning).font(.footnote).foregroundStyle(Color.deskRed)
                        }
                        Button(action:start) {
                            if busy { ProgressView().tint(.white) } else { Text("登录工作台") }
                        }.buttonStyle(DeskActionStyle())
                        Text("连接 youjieworks.com · 仅读取已授权的业务数据。退出后不保留会话。")
                            .font(.caption).foregroundStyle(Color.pageMuted)
                        Divider().padding(.top,8)
                        Button(action:preview) {
                            HStack {
                                Image(systemName:"play.rectangle")
                                VStack(alignment:.leading,spacing:4) {
                                    Text("体验本地演示").font(.subheadline.bold())
                                    Text("独立示例账号，不连接工作台").font(.caption).foregroundStyle(Color.pageMuted)
                                }
                                Spacer()
                                Image(systemName:"chevron.right").font(.footnote)
                            }.frame(minHeight:52).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }.disabled(busy).paper(23,28).padding(.horizontal,14)
                }.frame(width:w).frame(maxWidth:.infinity).padding(.bottom,24)
            }.scrollDismissesKeyboard(.interactively)
        }.background(AppRole.fde.canvas.ignoresSafeArea()).tint(AppRole.fde.ink)
        #if DEBUG && targetEnvironment(simulator)
        .task {
            if ProcessInfo.processInfo.arguments.contains("-wbFixture") {
                email = ProcessInfo.processInfo.arguments.contains("-wbFDE") ? "fde@example.invalid" : "preview@example.invalid"
                password = "fixture"
                start()
            }
        }
        #endif
    }
    func field<Content:View>(_ icon:String,@ViewBuilder _ content:()->Content)->some View {
        HStack(spacing:11) {
            Image(systemName:icon).foregroundStyle(Color.pageMuted).frame(width:22)
            content()
        }.textInputAutocapitalization(.never).autocorrectionDisabled()
            .frame(minHeight:53).padding(.horizontal,15).background(Color.deskPaper,in:RoundedRectangle(cornerRadius:17))
    }
    func start() {
        guard !busy else { return }
        let name = email.trimmingCharacters(in:.whitespacesAndNewlines)
        guard name.contains("@"), !password.isEmpty else { warning = "请填写工作邮箱和密码。"; return }
        guard !name.lowercased().hasSuffix("@youjie.demo"), name.lowercased() != "demo@example.com" else {
            warning = "示例账号仅用于下方的本地演示。"; return
        }
        focus = nil
        busy = true
        warning = ""
        Task { @MainActor in
            let api = WorkbenchAPI()
            defer { password = ""; busy = false }
            do {
                let verified = try await api.login(email:name,password:password)
                ready(api,verified)
            } catch {
                warning = (error as? WBFailure)?.localizedDescription ?? "连接失败，请检查网络后重试。"
                api.close()
            }
        }
    }
}

private struct WBSignedIn:View {
    @ObservedObject var session:WBSession
    @Environment(\.scenePhase) private var scene
    @State private var verify = false
    @State private var recovery = ""
    @State private var attempt = 0
    var body:some View {
        Group {
            if scene == .background { Color.deskPaper.ignoresSafeArea() }
            else if verify {
                VStack(spacing:18) {
                    if recovery.isEmpty { ProgressView("正在核对工作区权限") }
                    else {
                        Text(recovery)
                        Button("重新连接") { recovery = ""; attempt += 1 }
                        Button("退出登录") { session.terminate() }
                    }
                }.padding().task(id:attempt) {
                    guard scene == .active else { return }
                    do { try await session.validate(); verify = false }
                    catch { if !Task.isCancelled { recovery = session.failure(error) } }
                }
            } else {
                WBTabs(session:session).id(session.revision)
            }
        }
        .environmentObject(session)
        .overlay { if scene != .active { Color.deskPaper.ignoresSafeArea() } }
        .onChange(of:scene) { _, phase in
            if phase == .background { verify = true }
            if phase == .active && verify { attempt += 1 }
        }
    }
}
