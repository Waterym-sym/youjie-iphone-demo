import SwiftUI

extension DeskScreen {
    var active: [FieldStage] { m.stages.filter { $0.state.active } }
    var mine: [FieldStage] { active.filter { $0.owner != 0 || $0.step != .review } }
    var offers: FieldStage { m.stages[3] }
    var week: some View {
        HStack(spacing:0) {
            ForEach(21...27,id:\.self) { d in
                Button { day = d } label:{
                    VStack(spacing:6) {
                        Text(["一","二","三","四","五","六","日"][d-21]).font(.caption).foregroundStyle(day == d ? Color.deskBlue : .pageMuted)
                        Text("\(d)").font(.callout.bold()).minimumScaleFactor(0.7)
                    }.padding(.vertical,9).frame(maxWidth:.infinity)
                        .background(day == d ? AppRole.fde.mist : Color.clear,in:RoundedRectangle(cornerRadius:14))
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel("12 月 \(d) 日").accessibilityAddTraits(day == d ? .isSelected : [])
            }
        }.paper(10)
    }
    var countToday:Int {
        mine.count + [offers.state == .pending,!m.prepared,m.ticket < 2,m.diagnosis.isEmpty].filter { $0 }.count
    }
    var fieldHome: some View {
        VStack(alignment:.leading,spacing:10) {
            DayWelcome(role:.fde,number:countToday,hint:mine.isEmpty ? "明天 10:30 项目周会" : "18:00 前处理交付任务") { go(.tasks) }
            QuickStrip {
                QuickTile(index:0,title:"定向派单",note:"查看新邀请",icon:"paperplane") { s.home(1) }
                QuickTile(index:1,title:"现场记录",note:"快速记一笔",icon:"doc.text") { go(.write,m.current(m.selected)) }
                QuickTile(index:2,title:"工作日历",note:"看今日排期",icon:"calendar") { showWeek = true }
            }
            group("我的工作日历")
            week
            group(day == 23 ? "今日待办" : "12 月 \(day) 日","查看全部 ›") { go(.tasks) }
            if day == 23 {
                ForEach(mine,id:\.id) { q in
                    row(q.next,q.label,"checklist",q.state == .returned ? "待补交" : "待执行") { go(q.nextPage,q.id) }
                }
                secondaryTasks
                if countToday == 0 { small("今天的任务已处理完。") }
            } else if day == 24 {
                row("园区报表周会","10:30 · 线上会议","video",m.prepared ? "已准备" : "待准备") { go(.agenda) }
            } else { small("当天没有定时任务。") }
            if day == 23 {
                let finished = m.stages.filter { $0.state == .paid }
                if !finished.isEmpty {
                    group("已完成")
                    ForEach(finished,id:\.id) { item in
                        row(item.title,item.label,"checkmark.circle","已归档") { go(.track,item.id) }
                    }
                }
            }
            group("现场工作")
            row("工作任务","按期查看分工和复核","checklist") { go(.deskwork) }
            row("项目现场",m.stages[m.current(m.selected)].label,"building.2") { go(.bench,m.current(m.selected)) }
            row("驻场日志","\(m.notes.count) 篇 · 仅自己可见","book.closed") { go(.logs) }
            row("售前跟进",m.leadStatus,"briefcase") { go(.leads) }
            row("售后工单",m.ticketStatus,"wrench.and.screwdriver") { go(.tickets) }
        }.sheet(isPresented:$showWeek) {
            NavigationStack {
                ScrollView {
                    VStack(alignment:.leading,spacing:12) {
                        week
                        if day == 23 {
                            ForEach(mine,id:\.id) { q in
                                row(q.next,q.label,"checklist","18:00") { showWeek = false; go(q.nextPage,q.id) }
                            }
                            if mine.isEmpty { small("没有定时任务") }
                        } else if day == 24 {
                            row("园区报表周会","10:30 · 线上会议","video") { showWeek = false; go(.agenda) }
                        } else { small("当天没有定时任务。") }
                    }.padding(18)
                }.background(Color.deskPaper).navigationTitle("12 月 · 工作日历")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement:.confirmationAction) { Button("完成") { showWeek = false } } }
            }.presentationDetents([.medium,.large])
        }
    }
    @ViewBuilder var secondaryTasks: some View {
        if offers.state == .pending { row("确认合作安排","采购对账 · 团队承接","paperplane","v\(m.version)") { go(.terms,3) } }
        if !m.prepared { row("项目周会","明天 10:30 · 线上","video") { go(.agenda) } }
        if m.ticket < 2 { row("导出表格缺列","园区报表 · 第1期","wrench.and.screwdriver",m.ticketStatus) { go(.ticket,0) } }
        if m.diagnosis.isEmpty { row("仓储盘点评估","售前协助","briefcase",m.leadStatus) { go(.leads) } }
    }
    @ViewBuilder var todayPages: some View {
        switch r.page {
        case .today: fieldHome
        case .tasks:
            choose(["我来办","等回复"],$pick)
            if pick == 0 {
                VStack(spacing:8) {
                    ForEach(mine,id:\.id) { q in row(q.next,q.label,"checklist") { go(q.nextPage,q.id) } }
                    secondaryTasks
                }
                if mine.isEmpty && offers.state != .pending && m.prepared && m.ticket > 1 && !m.diagnosis.isEmpty { small("当前没有待办。") }
                row("会议安排",m.prepared ? "材料已准备" : "明天 10:30") { go(.agenda) }
                row("驻场日志","\(m.notes.count) 篇 · 仅自己可见","book.closed") { go(.logs) }
            } else {
                ForEach(m.stages.filter { ![.pending,.paid,.locked].contains($0.state) && (!$0.state.active || ($0.owner == 0 && $0.step == .review)) },id:\.id) { q in
                    row(q.next,q.label) { go(q.state == .declined ? .response : q.nextPage,q.id) }
                }
                if [2,3].contains(m.ticket) { row("导出表格缺列",m.ticketStatus) { go(.ticket,0) } }
                ForEach(m.issues.indices,id:\.self) { n in
                    if m.issues[n].state == 0 { row("待有解答复",m.issues[n].body) { go(.risks,m.issues[n].stage) } }
                }
                small("项目进度随有解和企业的办理结果更新。")
            }
        case .deskwork:
            group("按期执行")
            ForEach(m.stages.filter { $0.state.active || $0.step != .open },id:\.id) { q in
                row(q.title,q.label,"",q.step.rawValue) { go(.work,q.id) }
            }
            group("其他委托")
            row("售前协助",m.leadStatus) { go(.leads) }
            row("售后工单",m.ticketStatus) { go(.tickets) }
        case .agenda:
            tag("12 月 24 日   周四")
            Text("10:30 – 11:00").font(.largeTitle.bold()).monospacedDigit()
            title("园区报表周会")
            line("地点","线上会议")
            Divider()
            Text("核对导出字段、异常样例和需要人工确认的环节。")
            row("查看报表验证","第二期 · 工作记录","folder") { go(.bench,1) }
            primary(m.prepared ? "撤销已准备" : "材料已准备") { s.book.prepared.toggle() }
        case .logs:
            group("仅自己可见","写日志") { go(.write) }
            ForEach(m.notes.indices.reversed(),id:\.self) { n in
                row(String(m.notes[n].prefix(36)),m.stages[m.noteStages[n]].label + " · 12 月 23 日") { go(.note,m.noteStages[n],n) }
            }
        case .note:
            if m.notes.indices.contains(r.item) {
                tag(p.label + "   /   12 月 23 日")
                Text(m.notes[r.item]).lineSpacing(7)
                alt("修改记录") { go(.write,i,r.item) }
            }
        case .write:
            Picker("记录到",selection:$pick) {
                ForEach(m.stages.filter { $0.id < 3 || offers.state.contracted },id:\.id) { q in Text(q.label).tag(q.id) }
            }.disabled(r.item >= 0)
            input("现场观察","记下今天发现的问题", $a,7)
            line("仅自己可见","\(a.count) 字")
            primary("保存日志") {
                guard valid(a) else { return }
                if m.notes.indices.contains(r.item) { s.book.notes[r.item] = a; s.pop() }
                else { s.book.notes.append(a); s.book.noteStages.append(pick); s.pop(); if s.paths[s.tab].last?.page != .logs { go(.logs) } }
            }
        default: EmptyView()
        }
    }

    var invitation: some View {
        VStack(alignment:.leading,spacing:16) {
            HStack {
                Label("有解派单",systemImage:"paperplane").font(.subheadline.bold())
                Spacer()
                Text("v\(m.version)").font(.system(.footnote,design:.monospaced))
            }.foregroundStyle(Color.deskBlue)
            Text("采购对账").font(.title.bold())
            Text("梳理采购单与入库单的差异，验证人工复核流程。").font(.subheadline).lineSpacing(4)
            line("团队承接","6 周  /  2 期")
            Divider()
            small("本团队约定金额")
            HStack {
                Text(m.amount(18000)).font(.largeTitle.bold()).monospacedDigit()
                Spacer()
                Image(systemName:"arrow.up.right.circle.fill").font(.largeTitle).foregroundStyle(Color.deskBlue)
            }
        }.paper(16,21)
    }
    @ViewBuilder var offerPages: some View {
        switch r.page {
        case .offer:
            MetricStrip(role:.fde,data:[("收到派单",1),("待响应",offers.state == .pending ? 1 : 0),("已响应",offers.state == .pending ? 0 : 1)])
            choose(["待响应","已响应"],$pick)
            if (offers.state == .pending) == (pick == 0) {
                Button { go(pick == 0 ? .terms : .response,3) } label: { invitation }.buttonStyle(.plain)
            } else { small(pick == 0 ? "没有待响应的合作邀请。" : "还没有响应记录。") }
            group("售前协助")
            row("仓储盘点评估","核实账实差异的来源","briefcase",m.leadStatus) { go(.leads) }
        case .terms,.agree,.decline:
            tag("团队负责人   /   v\(m.version)")
            title("采购对账")
            if offers.state != .pending {
                row("查看响应记录",offers.state.rawValue) { go(.response,3) }
            } else if pick != m.version {
                Text("有解更新了安排，请重新核对。")
                primary("查看最新安排") { go(.terms,3) }
            } else if r.page == .decline {
                choose(["档期冲突","范围不符","地点不便"],$reason)
                input("补充原因","可选，补充具体原因",$a)
                primary("发给有解") { respond(["档期冲突","范围不符","地点不便"][reason] + (a.deskTrimmed.isEmpty ? "" : " · " + a)) }
            } else {
                line("预计启动","2027 年 1 月 5 日")
                line("周期","6 周 · 团队驻场")
                line("本团队金额",m.amount(18000))
                Divider()
                ForEach(3...4,id:\.self) { j in
                    let q = m.stages[j]
                    Text("第\(q.number)期  \(q.title) · \(j == 3 ? 2 : 4) 周").font(.headline)
                    small(q.standard)
                    if j == 3 { line("启动款",m.amount(3000)) }
                    line("尾款",m.amount(q.fee))
                }
                if r.page == .terms {
                    primary("核对合作安排") { go(.agree,3,pick) }
                    alt("无法承接") { go(.decline,3,pick) }
                } else {
                    tick("已核对本团队分工、验收要求和金额",$flag)
                    primary("确认承接 v\(pick)") { if flag { respond(nil) } else { s.alert = "请先核对合作安排。" } }
                }
            }
        case .response:
            title(offers.state.rawValue)
            tag("采购对账   /   v\(m.version)")
            Text(m.response)
            if offers.state == .pending { primary("查看最新邀请") { go(.terms,3) } }
            else if offers.state == .declined { small("已将原因交给有解，等待调整。") }
            else { row("进入项目","双方确认且启动款登记后可执行") { selectProject(3) } }
        case .rules:
            title("什么时候可以开工？")
            Text("01   有解向你或你负责的团队发出邀请。")
            Text("02   核对周期、交付范围和款项，确认同一版本。")
            Text("03   双方确认后，由有解启动项目并登记约定的启动款。")
            alt("返回派单") { s.pop() }
        case .leads,.visit,.diagnose: leadPage
        default: EmptyView()
        }
    }
    func respond(_ reason:String?) {
        if s.book.respond(pick,reason:reason) { go(.response,3) }
        else { s.alert = "安排已更新，请重新核对。" }
    }
    @ViewBuilder var leadPage: some View {
        tag("售前委托  S-07  /  " + m.leadStatus)
        title("仓储盘点评估")
        if !m.diagnosis.isEmpty {
            Text(m.diagnosis)
            small("建议已交回有解商务。")
        } else if r.page == .visit {
            input("拜访发现","哪一步发生了账实差异？",$a,4)
            input("下次跟进","谁来提供什么材料？",$b)
            primary("保存跟进") {
                guard valid(a,b) else { return }
                s.book.visitLog.append(a + "\n下一步 · " + b)
                s.pop()
            }
        } else if r.page == .diagnose {
            if m.visitLog.isEmpty { primary("先记录拜访") { go(.visit) } }
            else {
                choose(["建议试点","暂缓实施"],$pick)
                input("判断依据","引用访谈或抽样记录",$a,3)
                input("投入与限制","人员、周期或重新评估条件",$b)
                primary("交给有解商务") {
                    guard valid(a,b) else { return }
                    s.book.diagnosis = (pick == 0 ? "建议试点" : "暂缓实施") + "\n" + a + "\n" + b
                    s.book.notify("诊断建议已交回",.leads)
                    s.pop()
                }
            }
        } else {
            Text("盘点差异出现在哪一步？现有数据能否定位到具体单据？")
            primary("记录拜访") { go(.visit) }
            alt("提交诊断建议") { go(.diagnose) }
        }
        ForEach(m.visitLog.indices.reversed(),id:\.self) { n in Divider(); Text(m.visitLog[n]) }
    }
}
