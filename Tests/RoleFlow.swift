import Foundation

@main
struct RoleFlow {
    static func main() {
        // Each demo email lands on its own role.
        precondition(DemoAccount.authenticate(email: "internal@youjie.demo",
                                              password: "YoujieInternal")?.role == .internalTeam)
        precondition(DemoAccount.authenticate(email: "fde@youjie.demo",
                                              password: "YoujieFDE")?.role == .fde)
        precondition(DemoAccount.authenticate(email: "enterprise@youjie.demo",
                                              password: "YoujieEnterprise")?.role == .enterprise)
        // Legacy demo login and phone login keep landing on FDE.
        precondition(DemoAccount.authenticate(email: "demo@example.com",
                                              password: "YoujieDemo")?.role == .fde)
        precondition(DemoAccount.phoneSession.role == .fde)
        // Email matching ignores case and surrounding space.
        precondition(DemoAccount.authenticate(email: " FDE@Youjie.Demo ",
                                              password: "YoujieFDE")?.role == .fde)
        // Wrong password or unknown account does not sign in,
        // and one role's password does not open another role.
        precondition(DemoAccount.authenticate(email: "fde@youjie.demo",
                                              password: "wrong") == nil)
        precondition(DemoAccount.authenticate(email: "fde@youjie.demo",
                                              password: "YoujieInternal") == nil)
        precondition(DemoAccount.authenticate(email: "nobody@youjie.demo",
                                              password: "YoujieFDE") == nil)
        // Every role has its own five bottom tabs.
        precondition(AppRole.internalTeam.tabs == ["工作台", "商机", "项目", "消息", "我的"])
        precondition(AppRole.fde.tabs == ["今日", "机会", "项目", "消息", "我的"])
        precondition(AppRole.enterprise.tabs == ["首页", "需求", "项目", "消息", "我的"])
        for role in AppRole.allCases {
            precondition(role.tabIcons.count == role.tabs.count)
        }
        print("Role entry passed")
    }
}
