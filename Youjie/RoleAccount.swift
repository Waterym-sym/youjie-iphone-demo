import Foundation

/// The three permission types that allocate the whole app.
/// Sub-identities (operations / project manager / finance, enterprise admin /
/// member, personal / team FDE) live inside these, not beside them.
enum AppRole: String, CaseIterable, Identifiable {
    case internalTeam = "有解内部"
    case fde = "FDE"
    case enterprise = "企业"

    var id: String { rawValue }

    /// Bottom tab titles per role. FDE keeps its current five tabs;
    /// the other two shells start empty behind the same structure.
    var tabs: [String] {
        switch self {
        case .internalTeam: return ["工作台", "商机", "项目", "消息", "我的"]
        case .fde: return ["今日", "机会", "项目", "消息", "我的"]
        case .enterprise: return ["首页", "需求", "项目", "消息", "我的"]
        }
    }

    var tabIcons: [String] {
        switch self {
        case .internalTeam:
            return ["square.grid.2x2", "briefcase", "folder",
                    "bubble.left.and.bubble.right", "person"]
        case .fde:
            return ["calendar", "paperplane", "folder",
                    "bubble.left.and.bubble.right", "person"]
        case .enterprise:
            return ["house", "doc.text", "folder",
                    "bubble.left.and.bubble.right", "person"]
        }
    }
}

struct DemoSession: Equatable {
    let role: AppRole
    let email: String
}

/// Demo-only accounts. The role comes from which account signs in;
/// there is no real authorization behind this yet.
struct DemoCredential: Identifiable {
    let email: String
    let password: String
    let role: AppRole
    var id: String { email }
}

enum DemoAccount {
    static let accounts: [DemoCredential] = [
        DemoCredential(email: "internal@youjie.demo", password: "YoujieInternal", role: .internalTeam),
        DemoCredential(email: "fde@youjie.demo", password: "YoujieFDE", role: .fde),
        DemoCredential(email: "enterprise@youjie.demo", password: "YoujieEnterprise", role: .enterprise),
        // Legacy demo login keeps landing on the FDE pages.
        DemoCredential(email: "demo@example.com", password: "YoujieDemo", role: .fde),
    ]

    static func authenticate(email: String, password: String) -> DemoSession? {
        let normalized = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard let match = accounts.first(where: {
            $0.email == normalized && $0.password == password
        }) else { return nil }
        return DemoSession(role: match.role, email: match.email)
    }

    /// Phone-code login is part of the FDE demo, so it lands on FDE.
    static var phoneSession: DemoSession {
        DemoSession(role: .fde, email: "fde@youjie.demo")
    }
}
