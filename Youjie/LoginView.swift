import SwiftUI

private extension Color {
    static let loginBlue = Color(red:47/255,green:95/255,blue:193/255)
    static let loginInk = Color(red:23/255,green:44/255,blue:74/255)
    static let loginQuiet = Color(red:98/255,green:110/255,blue:127/255)
}

// Paths follow the public mark's 32 × 32 coordinate system.
private struct YoujieSign: View {
    var inverse = true
    var body: some View {
        Canvas { ctx, size in
            ctx.scaleBy(x:size.width/32, y:size.height/32)
            let box = Path(roundedRect:CGRect(x:2.5,y:11,width:17,height:17),cornerRadius:4.5)
            let circle = Path(ellipseIn:CGRect(x:11.5,y:3.5,width:18,height:18))
            let ink = GraphicsContext.Shading.color(inverse ? .white : .loginBlue)
            ctx.fill(box, with:ink)
            ctx.fill(circle, with:ink)
            ctx.clip(to:circle)
            ctx.fill(box, with:.color(Color(red:1,green:107/255,blue:87/255)))
        }.accessibilityHidden(true)
    }
}

private struct ChatSign: View {
    var body: some View {
        Canvas { ctx, size in
            ctx.scaleBy(x:size.width/34, y:size.height/30)
            let ink = GraphicsContext.Shading.color(Color(red:0.025,green:0.72,blue:0.39))
            let bubbles: [(CGFloat,CGFloat,CGFloat,CGFloat,Bool)] = [(1,1,24,21,true),(12,9,21,18,false)]
            for (x,y,w,h,left) in bubbles {
                let rect = CGRect(x:x,y:y,width:w,height:h)
                let oval = Path(ellipseIn:rect)
                if !left { ctx.stroke(oval, with:.color(.white), lineWidth:2.6) }
                ctx.fill(oval,with:ink)
                let tip = left ? rect.minX+3 : rect.maxX-3
                var tail = Path()
                tail.move(to:CGPoint(x:tip,y:rect.maxY+1.5))
                tail.addLine(to:CGPoint(x:tip+(left ? 6 : -6),y:rect.maxY-2))
                tail.addLine(to:CGPoint(x:tip+(left ? 1 : -1),y:rect.maxY-5))
                tail.closeSubpath()
                ctx.fill(tail, with:ink)
                for f: CGFloat in [0.34,0.66] {
                    ctx.fill(Path(ellipseIn:CGRect(x:rect.minX+rect.width*f-1.4,y:rect.minY+rect.height*0.30,width:2.8,height:2.8)),with:.color(.white))
                }
            }
        }.accessibilityHidden(true)
    }
}

private struct LoginPill: ButtonStyle {
    var color: Color = .loginBlue
    @Environment(\.accessibilityReduceMotion) var reduced
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Color.white)
            .frame(maxWidth:.infinity,minHeight:55)
            .background(color.gradient,in:Capsule())
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.22)))
            .shadow(color:color.opacity(0.17),radius:8,y:5)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .scaleEffect(configuration.isPressed && !reduced ? 0.975 : 1)
    }
}

private struct BrandBanner: View {
    let width: CGFloat
    let safeTop: CGFloat
    var body: some View {
        let height = width * 0.674
        VStack(alignment:.leading,spacing:width * 0.072) {
            HStack(spacing:5) {
                YoujieSign().frame(width:28,height:28)
                Text("有解").font(.system(size:21, weight:.bold))
                Rectangle().fill(.white.opacity(0.35)).frame(width:1,height:14).padding(.horizontal,6)
                Text("企业 AI 落地服务平台").font(.system(size:12)).foregroundStyle(Color.white.opacity(0.87))
            }.lineLimit(1).minimumScaleFactor(0.82)
            VStack(alignment:.leading, spacing:3) {
                Text("每个企业 AI")
                HStack(spacing:0) {
                    Text("落地难题都")
                    Text("有解").background(alignment:.bottom) {
                        Capsule().fill(Color(red:1,green:107/255,blue:87/255))
                            .frame(height:6).rotationEffect(.degrees(-3)).offset(y:-1)
                    }
                }
            }.font(.system(size:width*0.068,weight:.bold))
                .accessibilityElement(children:.ignore)
                .accessibilityLabel("每个企业 AI 落地难题都有解")
        }
        .foregroundColor(.white)
        .padding(.leading,width*0.063)
        .padding(.top,max(10,width*0.195-safeTop))
        .frame(width:width,height:max(160,height-safeTop),alignment:.topLeading)
        .background(alignment:.top) {
            Image("BrandNight").resizable()
                .frame(width:width,height:height+width*0.11)
                .offset(y:-safeTop).accessibilityHidden(true)
        }
    }
}

// Local interaction preview. The app never submits credentials or stores them.
struct LoginView: View {
    var onAuthenticated: (DemoSession) -> Void
    private enum Popup: String, Identifiable {
        case terms, privacy, invite, reset, wechat, consent
        var id: String { rawValue }
    }
    private enum Field: Hashable { case phone, code, email, password }
    @FocusState private var focus: Field?
    @State private var mail = false
    @State private var phone = ""
    @State private var code = ""
    @State private var issued: Date?
    @State private var receiver = ""
    @State private var email = ""
    @State private var password = ""
    @State private var revealed = false
    @State private var agreed = false
    @State private var popup: Popup?
    @State private var feedback = ""
    @State private var pending: DemoSession?
    @Environment(\.openURL) private var openURL

    private var mobileValid: Bool {
        phone.range(of:"^1[3-9][0-9]{9}$",options:.regularExpression) != nil
    }
    private func send() {
        guard mobileValid else { feedback = "请填写 11 位手机号"; focus = .phone; return }
        guard issued.map({Date().timeIntervalSince($0) >= 60}) ?? true else { return }
        receiver = phone
        issued = Date()
        code = ""
        feedback = ""
        focus = .code
    }
    private func begin() {
        focus = nil
        feedback = ""
        let session: DemoSession
        if mail {
            guard let matched = DemoAccount.authenticate(email: email, password: password) else {
                feedback = "邮箱或密码不正确，请用演示账号，勿输入真实密码"
                return
            }
            session = matched
        } else {
            guard let sent = issued, receiver == phone else { feedback = "请为当前号码获取验证码"; return }
            guard Date().timeIntervalSince(sent) <= 300 else { feedback = "验证码已过期，请重新获取"; return }
            guard code == "246810" else { feedback = "验证码错误，请输入 246810"; return }
            session = DemoAccount.phoneSession
        }
        pending = session
        guard agreed else { popup = .consent; return }
        finish()
    }
    private func finish() {
        password = ""; code = ""; issued = nil; popup = nil
        guard let session = pending else { return }
        pending = nil
        onAuthenticated(session)
    }
    private func loginMethod<Icon: View>(
        _ name: String, action: @escaping () -> Void, @ViewBuilder icon: () -> Icon
    ) -> some View {
        Button(action:action) {
            VStack(spacing:6) {
                icon()
                    .foregroundStyle(Color.loginBlue)
                    .frame(width:46,height:46)
                    .background {
                        Circle().fill(LinearGradient(colors:[.white,Color(red:0.96,green:0.97,blue:0.99)],
                                                     startPoint:.top,endPoint:.bottom))
                    }
                    .overlay(Circle().strokeBorder(Color(red:0.85,green:0.88,blue:0.94)))
                    .shadow(color:Color.loginInk.opacity(0.05),radius:3,y:2)
                    .accessibilityHidden(true)
                Text(name).font(.caption).foregroundStyle(Color.loginQuiet)
            }
            .frame(minWidth:56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(Text("\(name)登录"))
    }

    private var loginMethods: some View {
        HStack(alignment:.top,spacing:22) {
            loginMethod("微信",action:{
                focus = nil
                popup = .wechat
            }) {
                ChatSign().frame(width:25,height:22)
            }
            loginMethod(mail ? "手机号" : "邮箱",action:{
                focus = nil
                mail.toggle()
                revealed = false
                feedback = ""
            }) {
                Image(systemName:mail ? "iphone" : "envelope").font(.system(size:20,weight:.medium))
            }
        }.accessibilityElement(children:.contain).accessibilityLabel("切换登录方式")
    }

    private func input<V:View>(_ icon:String,@ViewBuilder _ inside:()->V) -> some View {
        HStack(spacing:10) {
            Image(systemName:icon).frame(width:21).foregroundStyle(Color.loginQuiet).accessibilityHidden(true)
            inside()
        }
        .font(.body).padding(.horizontal,15).frame(minHeight:56)
        .background(Color(red:0.952,green:0.965,blue:0.985),in:RoundedRectangle(cornerRadius:19,style:.continuous))
        .textInputAutocapitalization(.never).autocorrectionDisabled()
    }
    private var mobileFields: some View {
        VStack(spacing:14) {
            input("iphone") {
                Text("+86").font(.callout)
                Divider().frame(height:16)
                TextField("请输入手机号",text:$phone).keyboardType(.numberPad).focused($focus,equals:.phone)
                    .onChange(of:phone) { value in
                        phone = String(value.filter { $0.isASCII && $0.isNumber }.prefix(11))
                        feedback = ""
                    }
            }
            input("checkmark.shield") {
                TextField("请输入验证码",text:$code).keyboardType(.numberPad).focused($focus,equals:.code)
                    .onChange(of:code) { value in
                        code = String(value.filter { $0.isASCII && $0.isNumber }.prefix(6))
                        feedback = ""
                    }
                TimelineView(.periodic(from:.now, by:1)) { tick in
                    let left = Int(ceil(60 - tick.date.timeIntervalSince(issued ?? .distantPast)))
                    Button(left > 0 ? "\(left)s 后重发" : (issued == nil ? "获取验证码" : "重新获取"),action:send)
                        .font(.footnote.bold()).frame(minHeight:44).disabled(left > 0)
                        .fixedSize(horizontal:true,vertical:false)
                }
            }
        }
    }
    private var emailFields: some View {
        VStack(spacing:14) {
            input("envelope") {
                TextField("请输入邮箱地址",text:$email).keyboardType(.emailAddress)
                    .focused($focus,equals:.email).submitLabel(.next).onSubmit { focus = .password }
            }
            input("lock") {
                Group {
                    if revealed { TextField("请输入密码",text:$password) }
                    else { SecureField("请输入密码",text:$password) }
                }.focused($focus,equals:.password).onSubmit(begin)
                Button { revealed.toggle() } label: {
                    Image(systemName:revealed ? "eye" : "eye.slash").frame(width:44,height:44)
                }.accessibilityLabel(revealed ? "隐藏密码" : "显示密码")
            }
        }.onChange(of:password) { _ in feedback = "" }
    }

    @State private var afterDismiss = false
    private var helpers: some View {
        VStack(alignment:.leading,spacing:0) {
            if !feedback.isEmpty {
                Text(feedback).font(.caption).foregroundStyle(Color.red)
                    .padding(.top,6).accessibilityLabel("提示，" + feedback)
            }
            HStack {
                if mail {
                    Menu("填入演示账号") {
                        ForEach(Array(DemoAccount.accounts.prefix(3)), id: \.email) { account in
                            Button("\(account.role.rawValue) · \(account.email)") {
                                email = account.email
                                password = account.password
                                feedback = ""
                            }
                        }
                    }
                    Spacer()
                    Button("忘记密码？") { focus = nil; popup = .reset }
                } else {
                    Text(issued != nil && phone == receiver ? "演示验证码 246810" : "仅限演示，不发送短信")
                        .foregroundStyle(Color.loginQuiet)
                    Spacer()
                    Button("填入示例") { phone = "13800000000"; code = ""; feedback = "" }
                }
            }.font(.footnote).frame(minHeight:46)
        }
    }
    private var legalLinks: some View {
        HStack(spacing:0) {
            Button { agreed.toggle() } label: {
                Image(systemName:agreed ? "checkmark.circle.fill" : "circle")
                    .font(.system(size:18)).foregroundStyle(agreed ? Color.loginBlue : Color.loginQuiet)
                    .frame(width:44,height:44)
            }.accessibilityLabel("同意用户协议和隐私政策")
             .accessibilityValue(agreed ? "已勾选" : "未勾选")
            Text("我已阅读并同意")
            Button("《用户协议》") { focus = nil; popup = .terms }.frame(minHeight:44)
            Text("与")
            Button("《隐私政策》") { focus = nil; popup = .privacy }.frame(minHeight:44)
        }.font(.caption).foregroundColor(.loginQuiet)
            .padding(.horizontal,-8)
    }
    @ViewBuilder private func dialog(_ item:Popup) -> some View {
        VStack(spacing:18) {
            if item == .wechat {
                HStack(spacing:15) {
                    ChatSign().frame(width:40,height:36)
                    Text("· · ·").foregroundStyle(.secondary)
                    YoujieSign(inverse:false).frame(width:42,height:42)
                }
            }
            switch item {
            case .consent:
                Text("请先阅读并同意").font(.title2.bold())
                Text("登录前请阅读并同意《用户协议》和《隐私政策》。可返回登录页查看。")
                Button("同意并继续") {
                    agreed = true
                    afterDismiss = true
                    popup = nil
                }.buttonStyle(LoginPill())
            case .wechat:
                Text("微信登录暂未开通").font(.title2.bold())
                Text("可返回使用手机号或邮箱登录。")
            case .invite:
                Text("申请内测").font(.title2.bold())
                Text("有解正在内测。请联系平台工作人员申请账号。")
                Button("打开官网登录页") {
                    if let url = URL(string:"https://youjieworks.com/login") { openURL(url) }
                }.buttonStyle(LoginPill())
            case .reset:
                Text("忘记密码").font(.title2.bold())
                Text("请联系平台工作人员核实身份后重置密码。")
            case .terms:
                Text("用户协议 · 演示").font(.title2.bold())
                Text("仅供体验有解登录流程，不代表真实授权。正式协议待接入。")
            case .privacy:
                Text("隐私政策 · 演示").font(.title2.bold())
                Text("当前演示仅在本机校验示例输入，不会提交账号、密码或微信信息。正式政策待接入。")
            }
            Button(item == .consent ? "取消" : "返回登录") { popup = nil }
                .frame(minHeight:44)
        }.multilineTextAlignment(.center).padding(24)
            .tint(.loginBlue)
    }

    private func panel(height:CGFloat) -> some View {
        VStack(spacing:0) {
            if mail { emailFields } else { mobileFields }
            helpers
            Button("登录",action:begin).buttonStyle(LoginPill())
            Spacer(minLength:20)
            loginMethods
            legalLinks.padding(.top,5)
            HStack(spacing:6) {
                Text("还没有账号？").foregroundStyle(Color.loginQuiet)
                Button("申请内测") { focus = nil; popup = .invite }.frame(minHeight:44)
            }.font(.footnote)
        }
        .padding(.horizontal,24).padding(.top,36).padding(.bottom,12)
        .frame(minHeight:max(0,height))
        .background(alignment:.top) {
            RoundedRectangle(cornerRadius:33,style:.continuous).fill(Color.white)
                .padding(.bottom,-65)
        }
        .tint(.loginBlue)
        .environment(\.colorScheme,.light)
    }

    var body: some View {
        GeometryReader { geo in
            let width = min(geo.size.width,470)
            let inset = geo.safeAreaInsets.top
            ZStack(alignment:.top) {
                Color(red:13/255,green:31/255,blue:60/255).ignoresSafeArea()
                ScrollView {
                    VStack(spacing:0) {
                        BrandBanner(width:width,safeTop:inset)
                        panel(height:geo.size.height - max(160,width*0.674-inset)).frame(width:width)
                    }.frame(maxWidth:.infinity)
                }
                .scrollDismissesKeyboard(.interactively)
                .scrollIndicators(.hidden)

            }.overlay(alignment:.bottom) {
                Color.white.frame(height:geo.safeAreaInsets.bottom)
                    .offset(y:geo.safeAreaInsets.bottom).allowsHitTesting(false)
            }
        }
        .preferredColorScheme(.dark)
        .sheet(item:$popup,onDismiss:{
            if afterDismiss { afterDismiss = false; finish() }
        }) { item in
            ScrollView { dialog(item) }
                .presentationDetents([.medium,.large]).presentationDragIndicator(.visible)
                .preferredColorScheme(.light)
        }
    }
}
