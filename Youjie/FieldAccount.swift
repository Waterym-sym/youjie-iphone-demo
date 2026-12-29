import SwiftUI

extension DeskScreen {
    var notices: [Int] {
        m.notices.indices.reversed().filter { n in
            let event = m.notices[n]
            return pick == 0 || (pick == 1 && !event.read) || (pick == 2 && [.work,.phase,.compare,.track,.thread,.risks].contains(event.route.page))
        }
    }
    func eventStatus(_ target:DeskRoute) -> String {
        let q = m.stages[target.index]
        switch target.page {
        case .agenda: return m.prepared ? "已准备" : "待准备"
        case .ticket: return m.ticketStatus
        case .leads: return m.leadStatus
        case .thread: return "\(q.chat.count) 条讨论"
        case .dispute: return m.answered.contains(target.item) ? "已答复" : "待核对"
        case .proof: return ["待提供","核验中","已核验"][m.proof]
        case .risks: return "\(m.issues.filter{$0.stage == q.id && $0.state != 2}.count) 项未解决"
        default: return q.next
        }
    }
    @ViewBuilder var messagePages: some View {
        switch r.page {
        case .msg:
            row("协作话题","按项目和任务查看","bubble.left.and.bubble.right") { go(.topics) }
            choose(["全部","未读 \(m.unread)","项目"],$pick)
            VStack(spacing:0) {
                group("近期通知",m.unread > 0 ? "全部已读" : "已读完") {
                    for n in m.notices.indices { s.book.notices[n].read = true }
                }
                ForEach(notices,id:\.self) { n in
                    let e = m.notices[n]
                    row(e.text,e.route.page.rawValue,e.read ? "envelope.open" : "envelope.badge.fill") {
                        s.book.notices[n].read = true
                        go(.event,e.route.index,n)
                    }
                }
                if notices.isEmpty { small("此分类没有新消息。") }
            }
        case .event:
            if m.notices.indices.contains(r.item) {
                let e = m.notices[r.item]
                tag("有解 · " + e.route.page.rawValue)
                title(e.text)
                Divider()
                line("当前状态",eventStatus(e.route))
                primary("查看" + e.route.page.rawValue) {
                    if e.route.page == .compare && p.state != .returned { go(.track) }
                    else { s.push(e.route) }
                }
            }
        case .topics:
            ForEach(m.stages.filter { $0.state.active || $0.chat.count > 1 },id:\.id) { q in
                row(q.title,q.label,"bubble.left","\(q.chat.count) 条") { go(.thread,q.id) }
            }
            if !m.stages.contains(where:{ $0.state.active || $0.chat.count > 1 }) { small("暂无讨论。") }
        case .thread:
            tag(context)
            small("仅任务参与者可见")
            ForEach(p.chat.indices,id:\.self) { n in
                let mine = !p.chat[n].hasPrefix("项目经理")
                HStack {
                    if mine { Spacer(minLength:32) }
                    Text(p.chat[n]).lineSpacing(5).padding(14)
                        .background(mine ? Color.deskBlue.opacity(0.1) : Color.deskWash,in:RoundedRectangle(cornerRadius:14))
                    if !mine { Spacer(minLength:32) }
                }
            }
            if p.state.active {
                input("发到任务讨论","说明问题或需要的决定",$a)
                primary("发送") {
                    guard valid(a) else { return }
                    let author = who == 0 ? (i < 3 ? "本人" : "团队负责人") : p.worker
                    s.book.stages[i].chat.append(author + "\n" + a)
                    s.book.stages[i].awaitingReply = true
                    a = ""
                }
            }
            alt("查看任务") { go(.work) }
        default: EmptyView()
        }
    }
    var moneyHeader: some View {
        VStack(alignment:.leading,spacing:4) {
            HStack {
                small("本方已登记")
                tool(m.mask ? "eye.slash" : "eye","切换全部金额显示") { s.book.mask.toggle() }
                Spacer()
                if r.page == .me { Button("查看明细") { go(.money) } }
            }
            Text(m.amount(m.total)).font(.system(.largeTitle,design:.rounded).bold()).monospacedDigit()
            small("仅统计有解登记记录，到账请核对银行流水。")
        }.padding(.vertical,10)
    }
    @ViewBuilder var accountPages: some View {
        switch r.page {
        case .me:
            Button { go(.profile) } label: {
                HStack(spacing:15) {
                    Text("FDE").font(.system(.headline,design:.rounded).bold()).foregroundStyle(Color.white)
                        .frame(width:57,height:57).background(Color.fde(0x204fb8),in:Circle())
                    VStack(alignment:.leading,spacing:5) {
                        Text("合作工程师").font(.title3.bold())
                        small(m.city + " · " + m.skills)
                    }
                    Spacer()
                    Image(systemName:"chevron.right").foregroundStyle(.secondary)
                }.multilineTextAlignment(.leading)
            }.buttonStyle(.plain)
            Divider()
            moneyHeader
            Divider()
            VStack(spacing:0) {
                row("合作身份","","person.2","个人与团队") { go(.team) }
                row("可用档期","","calendar","\(m.available.count) 天") { go(.calendar) }
                row("合作安排","采购对账 · v\(m.version)","paperplane") { go(.terms,3) }
                row("本方结算","","creditcard") { go(.money) }
                row("资料核验","","checkmark.shield",["待提供","核验中","已核验"][m.proof]) { go(.proof) }
                row("偏好设置","","gearshape") { go(.settings) }
            }
        case .profile:
            title("合作工程师")
            line("服务城市",m.city)
            line("服务方向",m.skills)
            row("资料核验",["待提供","核验中","已核验"][m.proof]) { go(.proof) }
            primary("编辑档案") { go(.edit) }
        case .edit:
            input("服务城市","常驻城市",$a,1)
            input("服务方向","擅长的项目与技能",$b)
            primary("保存") { if valid(a,b) { s.book.city = a; s.book.skills = b; s.pop() } }
        case .proof:
            title(["提供资料","等待有解核验","资料已核验"][m.proof])
            small("仅使用演练材料。")
            if m.proof == 0 {
                tick("示例身份证明",checked(0))
                tick("示例能力证明",checked(1))
                primary("提交核验") {
                    if checks.count == 2 { s.book.proof = 1 }
                    else { s.alert = "请选择两份示例材料。" }
                }
            } else {
                line("身份证明","已提供")
                line("能力证明","已提供")
            }
        case .calendar:
            title("12 月")
            ForEach(21...27,id:\.self) { d in
                if d < 25 { line("12 月 \(d) 日",d < 23 ? "已过期" : (d == 23 ? "驻场" : "项目周会")) }
                else { tick("12 月 \(d) 日可驻场",checked(d)) }
                Divider()
            }
            primary("保存档期") { s.book.available = checks; s.pop() }
        case .money,.bill,.dispute: financialPage
        case .team:
            row("个人承接","园区报表","person") { go(.access,0) }
            row("团队负责人","采购对账","person.2") { go(.access,3) }
            small("仅查看当前项目身份和协作者的权限。")
        case .access:
            title(p.project)
            if i < 3 {
                Text("本人处理受邀项目、提交成果和核对个人款项。任务由有解复核。")
            } else {
                choose(["负责人","成员","联合伙伴"],$roleIndex)
                Text(["代表团队确认合作、分工、复核、交付并核对团队款项。","只可执行分配的任务、记录现场材料和参与任务讨论。","只可访问受托专项的材料和讨论，无整单提交和资金权限。"][roleIndex]).lineSpacing(6)
            }
            small("查看权限不会切换实际身份。")
        case .settings:
            Toggle("隐藏所有金额",isOn:$s.book.mask)
            Toggle("减少动态效果",isOn:$s.book.reduce)
            Divider()
            row("演练控制","模拟有解和企业的操作") { s.simulator = true }
            Button("重置演练",role:.destructive) { confirm = true }.frame(minHeight:44)
            Button("退出登录",role:.destructive) { logout() }.frame(minHeight:44)
            small("有解 FDE  0.7.0 · 数据仅在本次会话保留，退出后清空。")
        default: EmptyView()
        }
    }
    @ViewBuilder var financialPage: some View {
        if r.page == .money {
            moneyHeader
            choose(["已登记","待登记","未开放"],$pick)
            let list = m.bills.filter { $0.status == 2-pick }
            ForEach(list,id:\.key) { bill in
                row(m.stages[bill.index].label,bill.type,"",m.amount(bill.amount)) { go(.bill,bill.index,bill.key) }
            }
            if list.isEmpty { small("此分类暂无记录。") }
        } else if let bill = m.bills.first(where:{ $0.key == r.item }) {
            tag(bill.label + "   /   " + bill.type)
            Text(m.amount(bill.amount)).font(.largeTitle.bold()).monospacedDigit()
            Divider()
            line("项目",p.label)
            line("交付项",p.title)
            line("承接方",i < 3 ? "个人" : "本团队")
            Divider()
            if r.page == .bill {
                row("查看交付依据",p.state.rawValue) { go(.phase) }
                if bill.status == 2 { row("账款核对",m.disputes[bill.key] == nil ? "反馈登记差异" : (m.answered.contains(bill.key) ? "已答复" : "待核对")) { go(.dispute,i,bill.key) } }
            } else if let text = m.disputes[bill.key] {
                Text(text)
                small(m.answered.contains(bill.key) ? "有解已答复，请核对登记与银行流水日期。原登记金额保留。" : "已提交，等待有解财务核对。")
            } else if bill.status == 2 {
                input("差异说明","请勿填写账号或银行卡号",$a,4)
                primary("提交核对") { if valid(a) { s.book.disputes[bill.key] = a } }
            }
        }
    }
}

struct FieldSimulator: View {
    @ObservedObject var s: DeskSession
    var m:FieldBook { s.book }
    func act(_ text:String,_ work:@escaping ()->Void) -> some View {
        Button(text) { work(); s.simulator = false }
    }
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle("模拟正式提交断网",isOn:$s.book.offline)
                } footer: { Text("仅操作本机示例数据，不会发给企业或有解。") }
                ForEach(m.stages,id:\.id) { q in
                    let actions = m.actions.filter { $0.1 == q.id }
                    let verify = q.step == .review && q.owner == 0
                    if verify || !actions.isEmpty || q.awaitingReply {
                        Section(q.label) {
                            if verify {
                                act("有解复核通过") { review(q.id,true) }
                                act("有解退回复测") { review(q.id,false) }
                            }
                            ForEach(actions.indices,id:\.self) { n in
                                let choice = actions[n]
                                act(choice.0) { s.book.advance(q.id,choice.2) }
                            }
                            if q.awaitingReply {
                                act("项目经理回复讨论") {
                                    s.book.stages[q.id].chat.append("项目经理\n请先按确认的范围验证，新增内容单独记录。")
                                    s.book.stages[q.id].awaitingReply = false
                                    s.book.notify(q.title + "有新回复",.thread,q.id)
                                }
                            }
                        }
                    }
                }
                Section("协作与服务") {
                    if [2,3].contains(m.ticket) {
                        act("确认并关闭工单") { s.book.resolveTicket(close:true) }
                        act("重开工单") { s.book.resolveTicket(close:false) }
                    }
                    if m.proof == 1 {
                        act("资料核验通过") { s.book.proof = 2; s.book.notify("资料核验通过",.proof) }
                        act("退回资料") { s.book.proof = 0; s.book.notify("请重新提供资料",.proof) }
                    }
                    ForEach(m.issues.indices,id:\.self) { n in
                        if m.issues[n].state == 0 {
                            act("回复 · " + m.issues[n].body) {
                                let id = m.issues[n].stage
                                s.book.issues[n].state = 1
                                s.book.notify("现场问题已回复",.risks,id)
                            }
                        }
                    }
                    ForEach(m.bills,id:\.key) { bill in
                        if m.disputes[bill.key] != nil && !m.answered.contains(bill.key) {
                            act("财务回复 · " + m.stages[bill.index].label + bill.type) {
                                s.book.answered.insert(bill.key)
                                s.book.notify("账款核对已答复",.dispute,bill.index,bill.key)
                            }
                        }
                    }
                    Text("提交问题、工单或核对申请后，此处会出现对应操作。").font(.footnote).foregroundStyle(.secondary)
                }
            }.navigationTitle("演练").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement:.confirmationAction) { Button("完成") { s.simulator = false } } }
        }
    }
    func review(_ n:Int,_ pass:Bool) {
        s.book.stages[n].verify(byTeam:false,pass:pass)
        s.book.notify(pass ? "任务复核通过" : "需要复测异常样例",.work,n)
    }
}
