import SwiftUI

extension DeskScreen {
    var stages: [Int] { i < 3 ? [0,1,2] : [3,4] }
    var contracted: [Int] { offers.state.contracted ? [0,3] : [0] }
    func selectProject(_ n:Int) { s.book.selected = m.current(n); s.home(2) }
    var projectList: [Int] {
        contracted.filter { n in
            let j = m.current(n)
            let done = m.stages[j].state == .paid
            return (pick == 0 || (pick == 2) == done) && (query.deskTrimmed.isEmpty || m.stages[j].project.contains(query.deskTrimmed))
        }
    }
    @ViewBuilder var projectPages: some View {
        switch r.page {
        case .project,.projects:
            let completed = contracted.filter { m.stages[m.current($0)].state == .paid }.count
            MetricStrip(role:.fde,data:[("全部项目",contracted.count),("进行中",contracted.count-completed),("已归档",completed)])
            choose(["全部","在手","归档"],$pick)
            DeskSearch(hint:"搜索项目",value:$query)
            ForEach(projectList,id:\.self) { n in
                let q = m.stages[m.current(n)]
                let parts = m.stages.filter { $0.project == q.project }
                let done = parts.filter { $0.state == .accepted || $0.state == .paid }.count
                ProgressTile(role:.fde,name:q.project,note:"第\(q.number)期 · " + q.title,status:q.state.rawValue,done:done,total:parts.count) {
                    if r.page == .projects { selectProject(n) }
                    else { s.book.selected = q.id; go(.phase,q.id) }
                }
            }
            if projectList.isEmpty { alt("未找到项目，清空筛选") { query = ""; pick = 0 } }
            if r.page == .project && projectList.contains(i < 3 ? 0 : 3) {
                projectPanel
            }
        case .archive:
            title(p.project)
            ForEach(stages,id:\.self) { n in
                row(m.stages[n].title,"正式成果 · 第\(m.stages[n].number)期") { go(.versions,n) }
                row("本期尾款",m.amount(m.stages[n].fee)) { go(.bill,n,n) }
            }
        case .risk,.risks: issuesPage
        case .phase,.track,.compare,.versions,.version,.result: history
        case .editor,.check: submission
        default: EmptyView()
        }
    }
    @ViewBuilder var projectPanel: some View {
            Menu {
                ForEach(contracted,id:\.self) { n in
                    Button(m.stages[n].project) { selectProject(n) }
                }
                Button("全部项目") { go(.projects) }
            } label: {
                HStack {
                    Text(p.project).font(.title2.bold())
                    Image(systemName:"chevron.down").font(.footnote.bold())
                    Spacer()
                    small(i < 3 ? "个人承接" : "团队负责人")
                }.frame(minHeight:44)
            }
            HStack(alignment:.firstTextBaseline) {
                let completed = stages.filter { m.stages[$0].state == .paid }.count
                Text("交付进度").font(.headline)
                Spacer()
                small("已归档 \(completed) / \(stages.count) 期")
            }
            HStack(spacing:0) {
                ForEach(stages,id:\.self) { n in
                    let phase = m.stages[n]
                    Button { s.book.selected = n } label: {
                        VStack(alignment:.leading,spacing:8) {
                            HStack(spacing:6) {
                                if phase.state == .paid {
                                    Image(systemName:"checkmark.circle.fill").foregroundStyle(Color.deskBlue)
                                } else {
                                    Text(String(format:"%02d",phase.number)).font(.system(.footnote,design:.monospaced).weight(.semibold))
                                }
                                Rectangle().fill(n == i ? Color.deskBlue : Color.secondary.opacity(0.22)).frame(height:2)
                            }.frame(height:24)
                            Text(phase.title).font(.subheadline.weight(n == i ? .bold : .regular))
                            Text(phase.state.rawValue).font(.caption).foregroundStyle(.secondary)
                        }.frame(maxWidth:.infinity,alignment:.leading).padding(.trailing,5).contentShape(Rectangle())
                    }.foregroundStyle(n == i ? Color.deskBlue : Color.primary)
                        .accessibilityAddTraits(n == i ? .isSelected : [])
                }
            }
            VStack(alignment:.leading,spacing:10) {

                if p.state.active { title(p.next) }
                else { title(p.title + " · " + p.state.rawValue) }
                small(p.docs.last?.comment.nonempty ?? p.standard)
            }.paper()
            if p.state.active {
                primary(p.maySubmit ? "准备正式交付" : "进入现场工作台") { go(p.maySubmit ? .editor : .bench) }
                if p.maySubmit { row("现场工作台","调研、日志与复测","checklist") { go(.bench) } }
            } else if m.stages[m.current(i)].state == .paid { primary("项目归档") { go(.archive) } }
            VStack(spacing:8) {
                row("交付节点","验收要求与提交记录","doc.text") { go(.phase) }
                if p.state == .returned { row("退回与补件","v\(p.docs.count)","arrow.uturn.backward") { go(.compare) } }
                row("交接进度","","clock") { go(.track) }
                row("问题跟踪","","exclamationmark.bubble") { go(.risks) }
                if i < 3 { row("售后工单","第一期","wrench",m.ticketStatus) { go(.tickets,0) } }
                row("全部项目","","folder") { go(.projects) }
            }
    }
    @ViewBuilder var history: some View {
        tag(context)
        switch r.page {
        case .phase:
            title(p.state.rawValue)
            group("验收要求")
            Text(p.standard)
            if p.state == .returned { row("查看补件要求","v\(p.docs.count)") { go(.compare) } }
            if p.state.active { row("现场工作台",p.next) { go(.bench) } }
            if p.state.active || p.state == .locked { row("成果草稿",p.draft.body.isEmpty ? "尚未填写" : "继续编辑") { go(.editor) } }
            row("交接进度",p.trail.last ?? p.state.rawValue) { go(.track) }
            row("版本记录","\(p.docs.count) 份") { go(.versions) }
            if p.state == .accepted || p.state == .paid { row("本期尾款",m.amount(p.fee)) { go(.bill,i,i) } }
        case .track:
            title(p.state.rawValue)
            if p.state == .forward { small("有解已转交，等待企业验收。") }
            ForEach(p.trail.indices.reversed(),id:\.self) { n in
                HStack(alignment:.top,spacing:15) { tag(String(format:"%02d",n+1)); Text(p.trail[n]) }
                Divider()
            }
            if p.state == .returned { primary("核对补件") { go(.compare) } }
            if p.state == .paid || p.state == .accepted { row("查看款项登记") { go(.bill,i,i) } }
            if p.state == .paid && !p.last { row("进入下一期",m.stages[i+1].title) { go(.phase,i+1) } }
            row("版本记录") { go(.versions) }
        case .compare:
            if let doc = p.docs.last, p.state == .returned {
                title("v\(p.docs.count) 退回意见")
                Text(doc.comment).lineSpacing(5).foregroundStyle(Color.deskRed)
                Divider()
                row("上次提交",doc.body,"doc.text") { go(.version,i,p.docs.count-1) }
                if p.maySubmit { primary("编辑补交草稿") { go(.editor) } }
                else { primary("处理现场任务") { go(.work) } }
            } else { row("当前进度",p.state.rawValue) { go(.track) } }
        case .versions:
            if p.docs.isEmpty { small("还没有正式提交。") }
            ForEach(p.docs.indices.reversed(),id:\.self) { n in
                let doc = p.docs[n]
                row("v\(n+1)",doc.body,"doc",doc.comment.isEmpty ? p.state.rawValue : "已退回") { go(.version,i,n) }
            }
        case .version:
            if p.docs.indices.contains(r.item) {
                title("正式版 v\(r.item+1)")
                document(p.docs[r.item])
            }
        case .result:
            Image(systemName:"checkmark.circle").font(.largeTitle).foregroundStyle(Color.deskBlue)
            title("v\(r.item+1) 已交给有解")
            line("当前进度",p.state.rawValue)
            row("查看提交内容") { go(.version,i,r.item) }
            primary("查看交接进度") { go(.track) }
            alt("返回项目") { s.book.selected = i; s.home(2) }
        default: EmptyView()
        }
    }
    @ViewBuilder func document(_ doc:FieldDocument) -> some View {
        Text(doc.body).lineSpacing(5)
        if !doc.file.isEmpty { Label(doc.file,systemImage:"paperclip") }
        if !doc.link.isEmpty { Text(verbatim:doc.link).textSelection(.enabled) }
        if !doc.comment.isEmpty { Divider(); tag("有解反馈",true); Text(doc.comment) }
    }
    @ViewBuilder var submission: some View {
        tag(context)
        if !(p.state.active || p.state == .locked) {
            row("本期当前进度",p.state.rawValue) { go(.track) }
        } else if r.page == .editor {
            input("交付说明","写明交付内容与验证结果",$s.book.stages[i].draft.body,4)
            if !p.draft.file.isEmpty {
                row(p.draft.file,"点击移除","paperclip") { s.book.stages[i].draft.file = "" }
            }
            HStack {
                Button("选择文件") { importing = true }.buttonStyle(.bordered)
                Spacer()
                Button("使用示例材料") {
                    s.book.stages[i].draft = FieldDocument(body:p.title + "已完成，附核对明细与人工复核记录。",file:p.title+"记录.pdf")
                }
            }
            input("材料链接（可选）","https://",$s.book.stages[i].draft.link,1)
            small("草稿保存在本机。示例附件仅记录名称。")
            if p.maySubmit {
                primary("核对并提交") {
                    if p.draft.valid { go(.check) }
                    else { s.alert = "请填写正文，并附文件或有效的 HTTPS 链接。" }
                }
            } else if p.state.active { row("先完成任务复核",p.next) { go(.work) } }
            else { small("待上期尾款登记后可开始执行。") }
            alt("保存草稿并返回") { s.pop() }
        } else if p.maySubmit {
            title("提交给有解")
            line("待提交版本","v\(p.docs.count+1)")
            Divider()
            document(p.draft)
            Divider()
            small("仅提交以上内容。通过审核后由有解转交企业。")
            FDEHold(submit:{ send() },alternative:{ confirm = true })
            alt("改用点按确认") { confirm = true }
        } else { row("任务需重新复核",p.next) { go(.work) } }
    }
    func send() {
        guard s.scoped == nil else { return }
        if let error = s.book.submitStage(i,token:a) { s.alert = error; return }
        go(.result,i,p.docs.count-1)
    }
    @ViewBuilder var issuesPage: some View {
        tag(context)
        if r.page == .risk {
            choose(["数据","环境","业务口径"],$pick)
            input("问题与影响","描述阻塞、影响范围和需要的决定",$a,5)
            primary("发给有解协调") {
                guard valid(a) else { return }
                s.book.issues.append(DeskIssue(stage:i,body:["数据","环境","业务口径"][pick] + " · " + a))
                s.book.notify("现场问题已发出",.risks,i)
                s.pop()
            }
        } else {
            let ids = m.issues.indices.filter { m.issues[$0].stage == i }
            if ids.isEmpty { small("本期还没有现场问题。") }
            ForEach(ids.reversed(),id:\.self) { n in
                Divider()
                tag(["待回复","有解已回复","已解决"][m.issues[n].state])
                Text(m.issues[n].body)
                if m.issues[n].state > 0 { small("有解已协调，请重新核对现场条件。") }
                if m.issues[n].state == 1 { Button("确认解决") { s.book.issues[n].state = 2 } }
            }
            primary("记录现场问题") { go(.risk) }
        }
    }
}
private extension String {
    var nonempty:String? { isEmpty ? nil : self }
}
