import SwiftUI

struct ClockRow: View {
    let job: Job
    let actor: Actor
    var body: some View {
        if let owner = job.owner {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let late = context.date.timeIntervalSince(job.clockStart) >= Double(job.limit * 3600)
                VStack(alignment: .leading, spacing: 6) {
                    Text(owner == actor ? "待我处理" : owner.contractor ? "交付团队处理中" : owner.client ? "企业处理中" : "有解处理中")
                        .font(.subheadline)
                    HStack {
                        Text(job.clockStart, style: .timer).font(.title2.bold()).monospacedDigit()
                        Spacer()
                        Text(late ? "已超时" : "\(job.limit) 小时内").font(.caption)
                    }.foregroundStyle(late ? Color.red : Color.primary)
                }.accessibilityElement(children: .combine)
            }
        }
    }
}

struct GateView: View {
    @Binding var job: Job
    let actor: Actor
    @State private var proof = ""
    let labels = ["提供脱敏样本", "确认接口授权", "指定验收负责人", "核验测试环境"]
    var body: some View {
        List {
            if let date = job.permit {
                Section("YJ / \(String(job.id))") {
                    Text("准予进场").font(.title.bold()).foregroundStyle(.red)
                    Text(date, style: .date)
                    ShareLink(item: "有解 · 进场许可（模拟）\n\(job.name)\n\(date.formatted())\n四项开工条件已核对")
                }
            }
            ForEach(labels.indices, id: \.self) { i in
                Section(labels[i]) {
                    if let value = job.gate[i] {
                        Label(value, systemImage: "checkmark.seal")
                    } else if i == labels.indices.first(where: { job.gate[$0] == nil }) && job.owner == actor && job.stage == .access {
                        TextField("依据或编号，不填密码", text: $proof)
                        Button("归档证据") {
                            guard !proof.clean.isEmpty, job.stage == .access, job.owner == actor else { return }
                            job.gate[i] = proof.clean
                            proof = ""
                            if job.gate.count == 4 {
                                job.stage = .work
                                job.permit = Date()
                            }
                            if job.owner != actor || job.stage == .work { job.clockStart = Date() }
                            if let owner = job.owner {
                                job.messages.insert(Notice(recipient: owner, text: job.task), at: 0)
                            }
                        }.actionGlass(true).disabled(proof.clean.isEmpty)
                    } else { Text(i < 3 ? "等待企业负责人" : "等待项目经理") }
                }
            }
        }.paperBackground().navigationTitle(job.permit == nil ? "开工门禁" : "进场许可证")
    }
}

struct Takeover: View {
    @Binding var job: Job
    let actor: Actor
    let available: (Actor, Date) -> Bool
    @State private var note = ""
    @State private var day = Date()
    @State private var confirm = false
    var successor: Actor { job.fde == .fde ? .team : .fde }
    var body: some View {
        List {
            Section(job.name) {
                Text(job.permit == nil ? "待核对开工条件" : "已签发许可证")
                Text("已授权资料 \(job.attachments(actor).count) 版")
                Text(job.evidence[.accept] == nil ? "待正式验收" : "已验收")
                Text(job.evidence[.settle] == nil ? "待登记结算" : "结算已登记")
                Text("待办理 · " + job.milestone)
                if let t = job.transferDate {
                    Text(job.pending ? "演练限期 " + t.addingTimeInterval(86400).formatted() : "已确认接手")
                    if actor == .pm || actor == job.fde { Text(job.transfer); Text(job.drill) }
                }
            }
            if actor == .pm && !job.pending && [.work,.review,.revise,.relay].contains(job.stage) {
                Section("转交给 " + successor.rawValue) {
                    DatePicker("接手日期",selection: $day,in: Calendar.current.startOfDay(for: .now)...,displayedComponents: .date)
                    TextField("环境索引、遗留问题和下一步，不填密钥", text: $note, axis: .vertical)
                    if !available(successor,day) { Text("该日已有安排").foregroundStyle(.red) }
                    Button("生成接管包并更换负责人") { confirm = true }.actionGlass(true)
                        .disabled(note.clean.isEmpty || !available(successor,day))
                        .confirmationDialog("原负责人将失去项目访问权",isPresented: $confirm) {
                            Button("确认更换",role:.destructive) {
                                let next = successor
                                guard actor == .pm && available(next,day) && !job.pending else { return }
                                job.transfer = note.clean
                                job.fde = next
                                job.rosterDay = day
                                job.drill = ""
                                job.transferDate = Date()
                                job.clockStart = Date()
                                job.messages.insert(Notice(recipient: next, text: "请在 24 小时内完成接管演练"),at:0)
                            }
                        }
                }
            }
            if actor == job.fde && job.pending {
                TextField("填写实操复现结果",text: $note,axis:.vertical)
                Button("确认演练并接手") {
                    guard actor == job.fde && job.pending && !note.clean.isEmpty else { return }
                    job.drill = note.clean
                    job.clockStart = Date()
                    job.messages.insert(Notice(recipient: .admin,text: "接手演练完成"),at:0)
                }.actionGlass(true).disabled(note.clean.isEmpty)
            }
        }.paperBackground().navigationTitle("接管包")
    }
}

struct Schedule: View {
    @Binding var days: [Actor:Set<Date>]
    let actor: Actor
    let jobs: [Job]
    var body: some View {
        List {
            ForEach(0..<28,id:\.self) { i in
                let day = Calendar.current.date(byAdding:.day,value:i,to:Calendar.current.startOfDay(for: .now))!
                let busy = jobs.first { $0.fde == actor && $0.stage.rawValue >= Stage.invite.rawValue && $0.stage.progress < 5 && Calendar.current.isDate(day,inSameDayAs:$0.rosterDay) }
                Button {
                    if days[actor,default:[]].contains(day) { days[actor]?.remove(day) }
                    else { days[actor,default:[]].insert(day) }
                } label: {
                    HStack {
                        Text(day,style:.date)
                        Spacer()
                        Text(busy?.name ?? (days[actor,default:[]].contains(day) ? "休息" : "可接"))
                    }
                }.buttonStyle(ActionGlass()).disabled(busy != nil)
            }
        }.paperBackground().navigationTitle("档期日历")
    }
}
