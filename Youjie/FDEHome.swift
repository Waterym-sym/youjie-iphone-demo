import SwiftUI

struct FDEEntry: View {
    @State private var loggedIn = false
    init() {
        #if DEBUG
        let flags = ["today","offer","project","messages","profile","delivery","submitted"]
        _loggedIn = State(initialValue:flags.contains { ProcessInfo.processInfo.arguments.contains("-"+$0) })
        #endif
    }
    var body: some View {
        if loggedIn {
            FDEHome { loggedIn = false }
        } else {
            LoginView { _ in loggedIn = true }
        }
    }
}

struct FDEHome: View {
    @State var state = FDEModel()
    @Environment(\.colorScheme) var scheme
    @Environment(\.accessibilityReduceMotion) var reduced
    let logout: () -> Void
    init(logout:@escaping () -> Void) {
        self.logout = logout
        #if DEBUG
        var fixture = FDEModel()
        let args = ProcessInfo.processInfo.arguments
        for tab in FDEPage.allCases where args.contains("-\(tab)") { fixture.page = tab }
        if args.contains("-delivery") { fixture.open(.delivery) }
        if args.contains("-submitted") {
            fixture.open(.delivery)
            fixture.submit()
            fixture.sheet = nil
            fixture.page = .project
        }
        _state = State(initialValue:fixture)
        #endif
    }
    var backdrop:Color {
        switch state.page {
        case .offer: return .fde(0xffead7,night:0x3f281f)
        case .project: return .fde(0xc5dfff,night:0x173459)
        default: return .fde(0xe2ecff,night:0x172d53)
        }
    }
    var body: some View {
        ScrollView(showsIndicators:false) {
            VStack(alignment:.leading,spacing:0) {
                switch state.page {
                case .today: todayContent
                case .offer: opportunity
                case .project: projectContent
                case .messages: messages
                case .profile: profile
                }
            }.frame(maxWidth:510).padding(.horizontal,20).padding(.top,4).padding(.bottom,22)
        }.id(state.page)
        .safeAreaInset(edge:.bottom,spacing:0) { dock }
        .background(LinearGradient(stops:[.init(color:backdrop,location:0),.init(color:.fdeBase,location:0.52)],startPoint:.top,endPoint:.bottom).ignoresSafeArea())
        .foregroundStyle(Color.fdeText).buttonStyle(.plain).tint(.fdeAccent)
        .sheet(isPresented:Binding(get:{state.sheet != nil},set:{if !$0 {state.sheet = nil}})) {
            sheetBody
        }
    }
    var dock: some View {
        HStack(spacing:0) {
            ForEach(FDEPage.allCases,id:\.rawValue) { tab in
                let selected = state.page == tab
                Button {
                    withAnimation(reduced ? nil : .easeOut(duration:0.18)) { state.page = tab }
                } label: {
                    VStack(spacing:3) {
                        Image(systemName:tab.icon).font(.system(size:21,weight:.medium))
                            .overlay(alignment:.topTrailing) {
                                if tab == .messages && !state.unread.isEmpty {
                                    Circle().fill(Color.fde(0xff603b)).frame(width:8,height:8).offset(x:4,y:-2)
                                }
                            }
                        Text(tab.title).font(.caption2.weight(.semibold))
                    }.foregroundColor(selected ? .fdeAccent : .fdeMuted)
                    .frame(maxWidth:.infinity,minHeight:55)
                    .background(selected ? Color.fdeAccent.opacity(0.11) : Color.clear,in:Capsule())
                    .contentShape(Capsule())
                }.accessibilityAddTraits(selected ? .isSelected : [])
            }
        }.padding(5).modifier(FDEGlass()).shadow(color:.black.opacity(0.08),radius:9,y:4)
            .frame(maxWidth:510).padding(.horizontal,15).padding(.vertical,5)
    }
    var todayContent: some View {
        VStack(alignment:.leading,spacing:12) {
            HStack(alignment:.firstTextBaseline,spacing:12) {
                heading(state.day == 23 ? "今日" : state.day == 24 ? "明日" : "日程")
                Text("12 月 \(state.day) 日").font(.subheadline.weight(.medium)).foregroundStyle(Color.fdeMuted)
                Spacer()
                tool("bell","消息",dot:!state.unread.isEmpty) { state.page = .messages }
            }
            HStack(spacing:0) {
                ForEach(21...27,id:\.self) { d in
                    let active = d == state.day
                    Button { state.day = d } label: {
                        VStack(spacing:5) {
                            Text(["一","二","三","四","五","六","日"][d-21]).font(.caption).foregroundStyle(Color.fdeMuted)
                            Text("\(d)").font(.body.weight(.semibold)).foregroundColor(active ? .white : .fdeText)
                                .frame(minWidth:35,minHeight:35)
                                .background(active ? Color.fde(0x2460ee) : .clear,in:Circle())
                            Circle().fill(active ? Color.orange : Color.fdeAccent).frame(width:4,height:4).opacity(d == 23 || d == 24 ? 1 : 0)
                        }.frame(maxWidth:.infinity).contentShape(Rectangle())
                    }.accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            if state.day == 23 || state.day == 24 { duty } else { empty("当天没有安排","有新安排时会显示在这里。").fdePanel() }
            HStack {
                groupTitle(state.day == 23 ? "接下来" : "其他安排")
                Spacer()
                Button { state.page = .messages } label: {
                    HStack(spacing:4) { Text("全部消息"); Image(systemName:"chevron.right") }
                        .font(.footnote).foregroundStyle(Color.fdeMuted).frame(minHeight:44)
                }
            }
            VStack(spacing:0) {
                if state.pending { row(.terms,"paperplane","确认合作安排","示例项目 B · 待响应",.orange) }
                if state.pending && (state.day != 24 || !state.sent) { Divider().padding(.leading,72) }
                if state.day != 24 {
                    row(.meeting,"calendar","项目周会","示例园区 · 明天 10:30",.purple)
                } else if !state.sent {
                    row(.delivery,"doc.text","补交验证材料","示例园区 · 今天 18:00 前")
                } else if !state.pending { empty("已全部处理","等待有解更新进度。") }
            }.fdePanel()
            groupTitle("最近动态").padding(.top,6)
            if state.sent { row(.versions,"arrow.up.doc","已提交第三版材料","示例园区 · 等待有解审核").fdePanel() }
            else { row(.payment,"creditcard","第一期尾款已登记","示例园区 · 昨天",.teal).fdePanel() }
        }
    }
    var duty: some View {
        let meeting = state.day == 24
        let title = meeting ? "项目周会" : state.sent ? "已补交验证材料" : "补交验证材料"
        let due = meeting ? "明天 10:30" : state.sent ? "有解审核中" : "今天 18:00 截止"
        return VStack(alignment:.leading,spacing:0) {
            Label(due,systemImage:"clock").font(.footnote.weight(.medium))
            Text(title).font(.title2.bold()).padding(.top,13).minimumScaleFactor(0.8)
                .padding(.trailing,95)
            Text(meeting ? "示例园区" : "示例园区 · 第二期").font(.footnote).padding(.top,5)
            Button { state.open(meeting ? .meeting : .delivery) } label: {
                HStack { Text(meeting ? "查看安排" : state.sent ? "查看记录" : "查看补件"); Image(systemName:"arrow.right") }
                    .font(.subheadline.bold()).foregroundStyle(Color.fde(0x194cda))
                    .padding(.horizontal,17).frame(minHeight:44).background(.white,in:Capsule())
            }.padding(.top,22)
        }.foregroundStyle(.white).padding(21).frame(maxWidth:.infinity,minHeight:193,alignment:.leading)
            .background {
                GeometryReader { g in
                    ZStack(alignment:.bottomTrailing) {
                        LinearGradient(colors:[.fde(0x215eef),.fde(0x184bf2),.fde(0x65a5ff)],startPoint:.leading,endPoint:.trailing)
                        RadialGradient(colors:[.fde(0x8edffa),.clear],center:.topTrailing,startRadius:0,endRadius:200)
                        Image(decorative:"FineWaves").resizable()
                        Image(decorative:"DutyFolder").resizable().scaledToFit().frame(width:g.size.width*0.53)
                            .offset(x:g.size.width*0.04,y:-6)
                    }
                }
            }.clipShape(RoundedRectangle(cornerRadius:27,style:.continuous))
            .shadow(color:Color.blue.opacity(0.2),radius:10,y:6)
    }
}
