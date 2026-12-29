import SwiftUI

extension DeskScreen {
    var tests: [String] { ["常规样例结果正确","异常数据能被识别","人工复核可以接手"] }
    @ViewBuilder var workPages: some View {
        if [.tickets,.ticket,.repair].contains(r.page) { servicePage }
        else {
            tag(context)
            switch r.page {
            case .bench,.work: assignment
            case .assign:
                if p.id >= 3 && p.state.active && p.step == .open && who == 0 {
                    title("本期执行人")
                    choose(["本人","团队成员","联合伙伴"],$pick)
                    input("任务要求","交付要求和复核依据",$a,4)
                    small("协作者只可处理此任务。整期提交和款项仍由负责人管理。")
                    primary("确认分工") {
                        guard valid(a) else { return }
                        s.book.stages[i].owner = pick
                        s.book.stages[i].instruction = a
                        let worker = p.worker
                        s.book.stages[i].trail.append("执行人 · " + worker)
                        s.pop()
                    }
                } else { small("个人任务或已接收的任务不能更改分工。") }
            case .survey,.journal,.release: evidence
            case .qa,.fix: quality
            default: EmptyView()
            }
        }
    }
    @ViewBuilder var assignment: some View {
        if r.page == .bench {
            title(p.title)
            row("任务详情",p.worker,"person",p.step.rawValue) { go(.work) }
        } else {
            title(p.title + "任务")
            Text(p.instruction.isEmpty ? p.standard : p.instruction).lineSpacing(5)
            VStack(spacing:8) {
                line("执行人",p.worker)
                line("复核人",p.owner == 0 ? "有解项目经理" : "团队负责人")
                line("第 \(p.round) 轮",p.step.rawValue)
            }
            if s.scoped == nil && p.id >= 3 && p.step == .open && p.state.active {
                row("任务分工","指定成员或联合伙伴","person.2") { go(.assign) }
            }
            if p.state.active && p.owner != who && p.step != .done {
                if p.step == .review {
                    primary("复核通过") { s.book.stages[i].verify(byTeam:true,pass:true) }
                    alt("退回复测异常样例") { s.book.stages[i].verify(byTeam:true,pass:false) }
                } else {
                    primary("以\(p.worker)身份演练") { s.memberPath = []; s.scoped = i }
                }
            } else if p.state.active && p.step == .open {
                tick("已核实现场联系人、样本授权和执行条件",$flag)
                primary("接收任务") {
                    guard flag else { s.alert = "请先确认进场条件。"; return }
                    _ = s.book.stages[i].start(who)
                }
            } else if p.step == .review {
                small(who == 0 ? "已交有解复核，结果会发到消息。" : "已交给团队负责人，返回负责人视角进行复核。")
            }
        }
        if p.step != .open {
            VStack(spacing:0) {
                group("工作记录","讨论 \(p.chat.count)") { go(.thread) }
                row("现场调研",p.survey.isEmpty ? "记录流程与例外" : "已记录","doc.text") { go(.survey) }
                row("实施日志","\(p.journals.count) 条","book.closed") { go(.journal) }
                row("质量自检",p.qa.contains(-1) ? "需复测" : "通过 \(p.qa.filter{$0 == 1}.count) / 3","checklist") { go(.qa) }
                if p.last { row("部署与培训",p.training.isEmpty ? "待检查" : "已记录","person.2") { go(.release) } }
            }
        } else if p.state.active {
            row("任务讨论","\(p.chat.count) 条消息","bubble.left") { go(.thread) }
        }
        if working {
            if let next = p.missing { primary("继续" + next.rawValue) { go(next) } }
            else {
                primary("申请任务复核") {
                    if s.book.stages[i].request(who) { s.book.notify(p.title + "已申请复核",.work,i)
                        if who == 0 { s.book.post(.internalTeam,i,"现场任务待复核") } }
                }
            }
        }
        if s.scoped == nil {
            if p.state.active && p.step == .done { primary("整理正式交付材料") { go(.editor) } }
            if !p.state.active { row("查看交付进度",p.state.rawValue) { go(.phase) } }
            if p.step == .open && r.page == .bench && p.state.active { primary("查看接收条件") { go(.work) } }
            row("现场问题","联系有解协调","exclamationmark.bubble") { go(.risks) }
        }
    }
    @ViewBuilder var evidence: some View {
        if r.page == .survey {
            if !p.survey.isEmpty { Text(p.survey).lineSpacing(5); Divider() }
            if working {
                input("实际流程","从谁发起到谁核对？",$a)
                input("例外与人工判断","哪些情况需要人工介入？",$b)
                input("证据来源","仅记录脱敏样本的类型",$c,1)
                tick("已获得使用授权，未记录原始客户数据",$flag)
                primary("保存调研") {
                    guard valid(a,b,c),flag else { s.alert = "请补全记录并确认样本授权。"; return }
                    s.book.stages[i].survey = a + "\n例外 · " + b + "\n来源 · " + c
                    s.pop()
                }
                alt("填入脱敏示例") { a = "经办人导出清单后逐单核对。"; b = "空值交由主管复核。"; c = "脱敏导出样例" }
            }
        } else if r.page == .journal {
            small("本任务成员可见，个人驻场日志单独保存。")
            if working {
                input("完成的工作","记录今天的产物",$a,3)
                input("阻塞与下一步","需要谁协助？",$b)
                primary("追加实施记录") {
                    guard valid(a,b) else { return }
                    s.book.stages[i].journals.append("第\(p.round)轮 · \(p.worker)\n\(a)\n\(b)")
                    s.pop()
                }
                alt("填入脱敏示例") { a = "已整理对照清单和空值样本。"; b = "下一步复测异常分支。" }
            }
            ForEach(p.journals.indices.reversed(),id:\.self) { n in Divider(); Text(p.journals[n]) }
        } else if working && p.last {
            ForEach(0..<3,id:\.self) { n in
                tick(["试用人员可独立操作","已验证回退办法","已交接手册和培训记录"][n],checked(n))
            }
            input("交接与试用反馈","谁完成了试用？还需要什么支持？",$a,4)
            primary("完成上线检查") {
                guard checks.count == 3,valid(a) else { s.alert = "请完成三项检查并记录反馈。"; return }
                s.book.stages[i].training = a
                s.pop()
            }
        } else { Text(p.training) }
        if !working && p.survey.isEmpty && p.journals.isEmpty { small("历史期未提供现场记录。") }
    }
    @ViewBuilder var quality: some View {
        if r.page == .qa {
            HStack(alignment:.firstTextBaseline) {
                Text("\(p.qa.filter{$0 == 1}.count) / 3").font(.largeTitle.bold()).monospacedDigit()
                small("项通过")
                Spacer()
                if p.qa.contains(-1) { tag("需要复测",true) }
            }
            ForEach(0..<3,id:\.self) { n in
                Divider()
                HStack {
                    tag("0\(n+1)")
                    Text(tests[n]).font(.headline)
                    Spacer()
                    if p.qa[n] == 1 { Image(systemName:"checkmark.circle.fill").foregroundStyle(Color.deskBlue) }
                }
                if working {
                    if p.qa[n] == -1 {
                        Button("记录整改与复测") { go(.fix,i,n) }.foregroundStyle(Color.deskRed).frame(minHeight:44)
                    } else {
                        HStack(spacing:14) {
                            if p.qa[n] == 1 {
                                tag("已通过")
                                Spacer()
                                Button("更改结果") { s.book.stages[i].qa[n] = 0 }.frame(minHeight:44)
                            } else {
                                Button { s.book.stages[i].test(n,passed:true) } label: {
                                    Label("通过",systemImage:"checkmark").frame(maxWidth:.infinity,minHeight:44)
                                        .background(Color.deskBlue.opacity(0.08),in:RoundedRectangle(cornerRadius:12))
                                }
                                Button { s.book.stages[i].test(n,passed:false); go(.fix,i,n) } label: {
                                    Label("未通过",systemImage:"xmark").frame(maxWidth:.infinity,minHeight:44)
                                        .foregroundStyle(Color.deskRed).background(Color.deskRed.opacity(0.08),in:RoundedRectangle(cornerRadius:12))
                                }
                            }
                        }.font(.subheadline)
                    }
                } else { small(p.qa[n] == 1 ? "已通过" : (p.qa[n] == -1 ? "待整改" : "无记录")) }
            }
            primary("返回任务") { s.pop() }
        } else if working && p.qa.indices.contains(r.item) && p.qa[r.item] == -1 {
            title(tests[r.item])
            input("现象与修正","描述失败原因和处理方法",$a,3)
            input("复测依据","使用的样例与结果",$b,3)
            primary("记录复测通过") { retest(true) }
            alt("复测仍未通过") { retest(false) }
        }
        ForEach(p.repairs.indices.reversed(),id:\.self) { n in Divider(); small(p.repairs[n]) }
    }
    func retest(_ passed:Bool) {
        guard valid(a,b) else { return }
        s.book.stages[i].test(r.item,passed:passed,proof:a + "\n" + b)
        s.pop()
    }
    @ViewBuilder var servicePage: some View {
        if r.page == .tickets {
            row("导出表格缺列","园区报表 · 第1期","wrench",m.ticketStatus) { go(.ticket,0) }
        } else {
            tag("SR-012  /  园区报表 · 第1期")
            title("导出表格缺列")
            line("原验收范围","导出字段清单")
            line("状态",m.ticketStatus)
            Divider()
            Text("用户反馈导出表格少了一列。请对照已验收的字段清单核实。")
            if m.ticket == 0 {
                primary("接收工单") { s.book.ticket = 1 }
            } else if m.ticket == 1 {
                choose(["原范围缺陷","范围变更","新增需求"],$pick)
                if r.page == .ticket { primary(pick == 0 ? "处理与复测" : "提交评估说明") { go(.repair,0,pick) } }
                else {
                    input(pick == 0 ? "复现与修正" : "差异说明","描述核对结果",$a,3)
                    input(pick == 0 ? "复测结果" : "影响与建议","记录依据",$b,2)
                    primary(pick == 0 ? "已复测，交回确认" : "交给有解评估") { repair(true) }
                    if pick == 0 { alt("复测未通过，继续处理") { repair(false) } }
                }
            }
            ForEach(m.serviceLog.indices.reversed(),id:\.self) { n in Divider(); Text(m.serviceLog[n]) }
        }
    }
    func repair(_ ok:Bool) {
        guard valid(a,b) else { return }
        s.book.service(pick,["缺陷","变更","新增"][pick] + "\n" + a + "\n" + b,passed:ok)
        s.pop()
    }
}
