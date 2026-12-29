import SwiftUI

/// Empty shell for roles whose pages are not built yet: the role's own
/// bottom tabs are in place, every tab is blank for now, and 我的 carries
/// just the signed-in account and sign-out so roles can be switched.
struct RoleShell: View {
    let session: DemoSession
    let logout: () -> Void
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            ForEach(session.role.tabs.indices, id: \.self) { index in
                NavigationStack {
                    page(index)
                        .navigationTitle(session.role.tabs[index])
                }
                .tabItem {
                    Label(session.role.tabs[index],
                          systemImage: session.role.tabIcons[index])
                }
                .tag(index)
            }
        }
        .tint(Color.deskBlue)
        // Internal workbench keeps the dark operations-room look.
        .preferredColorScheme(session.role == .internalTeam ? .dark : nil)
    }

    @ViewBuilder
    private func page(_ index: Int) -> some View {
        if index == session.role.tabs.count - 1 {
            List {
                Section(session.role.rawValue) {
                    LabeledContent("账号", value: session.email)
                    LabeledContent("角色", value: session.role.rawValue)
                }
                Section {
                    Button("退出登录", role: .destructive) { logout() }
                }
            }
        } else {
            VStack(spacing: 10) {
                Text(session.role.rawValue)
                    .font(.headline)
                    .foregroundStyle(Color.deskBlue)
                Text("暂无内容")
                    .font(.title3.bold())
                Text("\(session.role.tabs[index])页面待建设")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.deskPaper)
        }
    }
}
