import Foundation

// Wire types. The server owns IDs, permissions, rounds and business state.
struct WBUser: Decodable, Equatable {
    let id: Int
    let name, role: String
}
struct WBContext: Decodable, Equatable {
    let user: WBUser
    let canManage, canManageAccounts, hasFdeProfile: Bool
    let teamViews, personalViews: [String]
    var staff: Bool { canManage && ["admin","operator"].contains(user.role) }
}
struct WBPage<T:Decodable>: Decodable {
    let docs: [T]
    let totalDocs, totalPages, page: Int
}
struct WBOverview: Decodable {
    let todo: WBPage<WBTodo>?
    let errors: [String]
}
struct WBTodo: Decodable {
    let key, actionLabel, title, kind: String
    let id: Int
    let nodeKey, phase, dueAt, note: String?
    let overdue: Bool?
}
struct WBRecord: Decodable {
    let id: Int
    let title, kind, status, stateLabel: String
    let number, updatedAt, dueAt, summary, roleLabel, turnLabel, nextStep, projectRole: String?
}
struct WBTarget: Decodable {
    let view: String
    let id: Int?
    let manage: Bool
}
struct WBFile: Decodable {
    let name, href: String
    let id: Int
}
struct WBNode: Decodable {
    struct Note: Decodable { let label, text: String }
    struct Version: Decodable {
        let round: Int
        let at, body, receiverNote: String?
        let files: [WBFile]
    }
    let nodeKey, role, title, state, waitingLabel, caption: String
    let dueAt, body: String?
    let round, planVersion: Int
    let mine: Bool
    let actions: [String]
    let files: [WBFile]
    let notes: [Note]
    let versions: [Version]?
}
struct WBPhase: Decodable {
    let no: Int
    let label, name, summary, state: String
    let dueAt, acceptance: String?
    let nodes: [WBNode]
}
struct WBFlow: Decodable {
    struct Sign: Decodable { let party, state, nodeKey: String; let mine: Bool }
    let viewer: String
    let phases: [WBPhase]
    let sign: [Sign]
    // Do not count hidden enterprise nodes as unaccepted on the FDE side.
    var acceptance: String? {
        let deliveries = phases.flatMap(\.nodes).filter { $0.role == "delivery" }
        guard !phases.isEmpty, phases.allSatisfy({ $0.nodes.filter { $0.role == "delivery" }.count == 1 }) else { return nil }
        return "已验收 \(deliveries.filter { $0.state == "done" }.count) / \(phases.count) 期"
    }
}
struct WBDetail: Decodable {
    struct Event: Decodable { let action, at: String; let note: String? }
    struct Terms: Decodable { let scope, timeline, acceptance: String? }
    struct Info: Decodable { let flowVersion: Int?; let pauseReason: String?; let terms: Terms? }
    let record: WBRecord
    let flow: WBFlow?
    let allowedActions: [String]
    let history: [Event]?
    let data: Info?
    // Other record kinds may have unrelated shapes under "data".
    enum CodingKeys: String, CodingKey { case record, flow, allowedActions, history, data }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy:CodingKeys.self)
        record = try c.decode(WBRecord.self,forKey:.record)
        flow = try c.decodeIfPresent(WBFlow.self,forKey:.flow)
        allowedActions = try c.decodeIfPresent([String].self,forKey:.allowedActions) ?? []
        history = try c.decodeIfPresent([Event].self,forKey:.history)
        data = try? c.decode(Info.self,forKey:.data)
    }
}
struct WBLocation: Hashable {
    let kind: String
    let id: Int
    let manage: Bool
    var node: String? = nil
    var webPath: String {
        let view = ["projects","invitations","project-submissions"].contains(kind) ? "projects" :
            (manage ? (["fde-applications","academy-applications"].contains(kind) ? "people" : "demands") : "submissions")
        var c = URLComponents()
        c.path = "/workspace"
        c.queryItems = ["view":view,"kind":kind,"id":String(id),"manage":manage ? "1":"0"].map { URLQueryItem(name:$0.key,value:$0.value) }
        if let node { c.queryItems?.append(URLQueryItem(name:"node",value:node)) }
        return c.string ?? "/workspace"
    }
}

enum WBFailure: Error, LocalizedError {
    case login, expired, forbidden, unavailable, limited, invalid, server, file
    var errorDescription: String? {
        switch self {
        case .login: return "邮箱或密码不正确，或账号暂时无法登录。"
        case .expired: return "会话已失效，请重新登录。"
        case .forbidden: return "当前账号无权查看，或负责人已变更。"
        case .unavailable: return "这条记录已移除或暂不可用。"
        case .limited: return "请求过于频繁，请稍后再试。"
        case .invalid: return "工作台未返回预期数据，请刷新或前往网页版。"
        case .server: return "工作台暂时不可用，请稍后重试。"
        case .file: return "附件无效、超出预览限制或不支持预览。"
        }
    }
}
private final class WBRedirectPolicy: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session:URLSession, task:URLSessionTask, willPerformHTTPRedirection response:HTTPURLResponse,
                    newRequest request:URLRequest, completionHandler:@escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}
final class WorkbenchAPI: @unchecked Sendable {
    static let origin = URL(string:"https://youjieworks.com")!
    let base: URL
    private let session: URLSession
    private let prefix = "/api/workspace/v2/"
    init() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-wbFixture") {
            base = URL(string:"http://127.0.0.1:18764")!
        } else { base = Self.origin }
        #else
        base = Self.origin
        #endif
        let config = URLSessionConfiguration.ephemeral
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.urlCache = nil
        config.urlCredentialStorage = nil
        config.timeoutIntervalForRequest = 18
        config.timeoutIntervalForResource = 40
        config.httpShouldSetCookies = true
        session = URLSession(configuration:config,delegate:WBRedirectPolicy(),delegateQueue:nil)
    }
    func close() { session.invalidateAndCancel() }
    deinit { close() }
    func logout() async {
        defer { close() }
        _ = try? await request("/api/users/logout",post:[:])
    }
    private func request(_ path:String, params:[String:String] = [:], post:[String:String]? = nil, file:Bool = false) async throws -> (Data,String) {
        guard var c = URLComponents(string:base.absoluteString + path) else { throw WBFailure.invalid }
        if !params.isEmpty { c.queryItems = params.map { URLQueryItem(name:$0.key,value:$0.value) } }
        guard let url = c.url, url.host == base.host, url.scheme == base.scheme, url.port == base.port else { throw WBFailure.invalid }
        var req = URLRequest(url:url)
        req.setValue(file ? "application/pdf,image/*" : "application/json",forHTTPHeaderField:"Accept")
        if let post {
            req.httpMethod = "POST"
            req.httpBody = try JSONEncoder().encode(post)
            req.setValue(base.absoluteString,forHTTPHeaderField:"Origin")
            req.setValue("application/json",forHTTPHeaderField:"Content-Type")
        }
        let (data,response) = try await session.data(for:req)
        try Task.checkCancellation()
        guard let http = response as? HTTPURLResponse else { throw WBFailure.invalid }
        switch http.statusCode {
        case 200..<300: break
        case 401: throw path == "/api/portal/login" ? WBFailure.login : WBFailure.expired
        case 403: throw WBFailure.forbidden
        case 404,410: throw WBFailure.unavailable
        case 423,429: throw WBFailure.limited
        case 400,422: throw path == "/api/portal/login" ? WBFailure.login : WBFailure.invalid
        default: throw WBFailure.server
        }
        return (data,http.mimeType ?? "")
    }
    private func json<T:Decodable>(_ path:String,_ params:[String:String] = [:],post:[String:String]? = nil) async throws -> T {
        let (data,type) = try await request(path,params:params,post:post)
        guard type == "application/json" else { throw WBFailure.invalid }
        do { return try JSONDecoder().decode(T.self,from:data) }
        catch { throw WBFailure.invalid }
    }
    private struct Login: Decodable { let user:WBUser? }
    func login(email:String,password:String) async throws -> WBContext {
        let initial:Login = try await json("/api/portal/login",post:["email":email,"password":password])
        let verified:Login = try await json("/api/portal/me")
        guard let id = initial.user?.id, id == verified.user?.id else { throw WBFailure.expired }
        return try await context(id:id)
    }
    func context(id:Int) async throws -> WBContext {
        let value:WBContext = try await json(prefix+"context")
        guard id == value.user.id else { throw WBFailure.expired }
        return value
    }
    func overview(manage:Bool,page:Int) async throws -> WBPage<WBTodo> {
        let value:WBOverview = try await json(prefix+"overview",["manage":manage ? "1":"0","page":String(page),"limit":"20"])
        guard value.errors.isEmpty, let todo = value.todo else { throw WBFailure.invalid }
        return todo
    }
    func list(view:String,manage:Bool,page:Int,search:String = "",filter:String = "") async throws -> WBPage<WBRecord> {
        var p = ["view":view,"manage":manage ? "1":"0","page":String(page),"limit":"20","q":search]
        if view == "projects" {
            p["kind"] = "projects"
            if filter == "assignments" && !manage { p["role"] = "fde"; p["status"] = "pending_start" }
            if ["fde","enterprise"].contains(filter) && !manage { p["role"] = filter }
        }
        if view == "messages" && filter == "unread" { p["status"] = "unread" }
        if view == "demands" || view == "submissions" { p["kind"] = "demands" }
        return try await json(prefix+"list",p)
    }
    private struct Route: Decodable { let target:WBTarget? }
    func target(_ message:Int) async throws -> WBLocation {
        let result:Route = try await json("/api/workspace/messages/\(message)/target")
        guard let t = result.target,let id = t.id,id > 0 else { throw WBFailure.unavailable }
        return WBLocation(kind:t.view,id:id,manage:t.manage)
    }
    func detail(_ item:WBLocation) async throws -> WBDetail {
        let result:WBDetail = try await json(prefix+"detail",["kind":item.kind,"id":String(item.id),"manage":item.manage ? "1":"0"])
        guard result.record.id == item.id, result.record.kind == item.kind else { throw WBFailure.invalid }
        if let flow = result.flow {
            let viewers = item.manage ? ["admin","operator"] : ["fde","enterprise"]
            guard viewers.contains(flow.viewer) else { throw WBFailure.forbidden }
        }
        return result
    }
    static func fileParameters(_ file:WBFile) throws -> [String:String] {
        guard let c = URLComponents(string:file.href), c.scheme == nil, c.host == nil,
              c.path == "/api/workspace/v2/file", c.fragment == nil else { throw WBFailure.file }
        var p = [String:String]()
        for item in c.queryItems ?? [] {
            guard ["node","file","round"].contains(item.name), p[item.name] == nil,
                  let v = item.value, let n = Int(v), n >= (item.name == "round" ? 0 : 1) else { throw WBFailure.file }
            p[item.name] = String(n)
        }
        guard p["file"] == String(file.id), p["node"] != nil else { throw WBFailure.file }
        return p
    }
    func attachment(_ file:WBFile) async throws -> (Data,String) {
        let result = try await request(prefix+"file",params:Self.fileParameters(file),file:true)
        guard !result.0.isEmpty, result.0.count <= 10*1024*1024,
              ["application/pdf","image/png","image/jpeg","image/webp"].contains(result.1) else { throw WBFailure.file }
        return result
    }
}
