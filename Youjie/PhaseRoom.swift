import SwiftUI

struct PhaseRoom: View {
    @ObservedObject var store: DeskSession
    let role: AppRole
    let index: Int
    let logout: () -> Void
    @State private var decision: WorkspaceAction?
    @State private var showHistory = false
    @State private var result = ""
    private var phase: WorkspacePhase { store.book.workspace(role)[index] }
    private var staff: Bool { role == .internalTeam }
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                Text(phase.status).font(.subheadline.weight(.semibold))
                    .foregroundStyle(phase.mine ? Color.deskRed : Color.deskBlue)
                Text(phase.title).font(.title.bold())
                if !result.isEmpty {
                    Label(result,systemImage:"checkmark.circle.fill").foregroundStyle(Color.deskBlue)
                }
                timeline
                if !phase.copies.isEmpty || phase.completed { sealTicket }
                Divider()
                Text("本期验收要求").font(.headline)
                Text(phase.requirement).lineSpacing(4)
                if index >= 3 { agreement }
                if let latest = phase.records.last { document(latest) }
                if let copy = phase.copies.last { document(copy) }
                if !phase.taskEvidence.isEmpty {
                    Text("任务记录").font(.headline)
                    ForEach(phase.taskEvidence.indices,id:\.self) { n in
                        Text(phase.taskEvidence[n]).font(.subheadline)
                    }
                }
                if !staff && phase.copies.isEmpty && !phase.locked && !phase.actions.contains(.agree) {
                    Text("有解转交本期材料后，你会收到验收通知。").font(.subheadline).foregroundStyle(.secondary)
                }
                if phase.actions.contains(.relay) {
                    Text("只需调整说明时可直接整理重发。需要返工时，将修改要求交给 FDE。")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                ForEach(phase.actions) { action in
                    let button = Button(action.rawValue) { decision = action }
                    if phase.actions.first == action {
                        button.buttonStyle(DeskActionStyle())
                    } else {
                        button.frame(maxWidth:.infinity,minHeight:44)
                    }
                }
                if !phase.records.isEmpty || !phase.copies.isEmpty {
                    Divider()
                    DisclosureGroup("版本记录",isExpanded:$showHistory) {
                        VStack(alignment:.leading,spacing:12) {
                            ForEach(phase.copies.reversed()) { document($0) }
                            ForEach(phase.records.reversed()) { document($0) }
                        }.padding(.top,12)
                    }
                }
            }
            .frame(maxWidth:550,alignment:.leading).padding(21)
        }.background(Color.yjBackground.ignoresSafeArea())
        .navigationTitle(phase.label).navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible,for:.navigationBar)
        .toolbar { ToolbarItem(placement:.navigationBarTrailing) { Button("切换账号",action:logout).font(.subheadline) } }
        .sheet(item:$decision) { action in
            DecisionSheet(store:store,role:role,phase:phase,action:action) {
                result = action.rawValue + " · 已记录"
            }
        }
    }

    private var timelineSteps: [StatusTimeline.Step] {
        let submitted = !phase.records.isEmpty || !phase.copies.isEmpty || phase.completed
        let reviewed = !phase.copies.isEmpty || phase.completed || phase.actions.contains(.publish)
        let published = !phase.copies.isEmpty || phase.completed
        let accepted = phase.completed
        // token carries the handoff state raw value; 已归档 means tail payment registered.
        let paid = phase.token.split(separator:"/").dropFirst().first == "已归档"
        let done = [submitted,reviewed,published,accepted,paid]
        let titles = ["FDE 提交成果","有解审核","转交企业版","企业验收","尾款登记"]
        var currentAssigned = false
        return zip(titles,done).map { title,isDone in
            if isDone { return StatusTimeline.Step(title,status:.complete) }
            if !phase.locked && !currentAssigned {
                currentAssigned = true
                return StatusTimeline.Step(title,status:.current)
            }
            return StatusTimeline.Step(title,status:.pending)
        }
    }

    @ViewBuilder var timeline: some View {
        VStack(alignment:.leading,spacing:10) {
            Text("交付进度").font(.headline).foregroundStyle(Color.yjInk)
            StatusTimeline(steps:timelineSteps,tint:Color.yjOrange,expandsCurrent:false)
        }.yjCard()
    }

    private var sealNumber: String { "YJ-2026-000\(phase.id + 1)" }
    private var sealCode: String {
        String(format:"%04X %04X",(phase.id + 1) * 0x9f2c % 0x10000,(phase.copies.count + 1) * 0xa41b % 0x10000)
    }

    @ViewBuilder var sealTicket: some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Label("封印交接",systemImage:"seal").font(.headline).foregroundStyle(Color.yjInk)
                Spacer()
                Text("交接单号 " + sealNumber).font(.caption).foregroundStyle(Color.yjSecondary)
            }
            HStack(alignment:.center,spacing:16) {
                VStack(alignment:.leading,spacing:6) {
                    Text("FDE → 企业").font(.title3.bold()).foregroundStyle(Color.yjInk)
                    Text(phase.label).font(.subheadline).foregroundStyle(Color.yjSecondary)
                    Text(phase.copies.isEmpty ? "已验收" : "企业版第 \(phase.copies.count) 版")
                        .font(.subheadline).foregroundStyle(Color.yjSecondary)
                    Text("封印码 " + sealCode)
                        .font(.subheadline.weight(.semibold)).monospaced()
                        .foregroundStyle(Color.yjBlue)
                }
                Spacer()
                QRCode(sealNumber + " · " + phase.label + " · 企业版\(phase.copies.count)")
                    .frame(width:132,height:132)
            }
            Text("扫码核对交接链").font(.caption).foregroundStyle(Color.yjSecondary)
        }.yjCard()
    }

    @ViewBuilder var agreement: some View {
        VStack(alignment:.leading,spacing:10) {
            Text("合作安排 v\(store.book.version)").font(.headline)
            Text("团队驻场 · 6 周").font(.subheadline)
            ForEach(store.book.workspace(role).filter { $0.id >= 3 },id:\.id) { item in
                Text(item.title + (item.id == 3 ? " · 2 周" : " · 4 周")).font(.subheadline.bold())
                Text(item.requirement).font(.footnote)
                if !staff { Text("企业约定应付 ¥10,000").font(.subheadline).monospacedDigit() }
            }
            if !staff { Text("本方合计 ¥20,000").font(.headline) }
        }.frame(maxWidth:.infinity,alignment:.leading).padding(15)
            .background(Color.deskWash,in:RoundedRectangle(cornerRadius:12))
    }

    func document(_ item:ReviewRecord) -> some View {
        VStack(alignment:.leading,spacing:10) {
            Label(item.title,systemImage:"doc.text").font(.subheadline.bold()).foregroundStyle(Color.deskBlue)
            Text(item.body).lineSpacing(3).textSelection(.enabled)
            if !item.detail.isEmpty {
                Divider()
                Text(item.detail).font(.subheadline).foregroundStyle(.secondary).textSelection(.enabled)
            }
        }.frame(maxWidth:.infinity,alignment:.leading).padding(15)
            .background(Color.deskBlue.opacity(0.065),in:RoundedRectangle(cornerRadius:12))
    }
}

private struct DecisionSheet: View {
    @ObservedObject var store: DeskSession
    let role: AppRole
    let phase: WorkspacePhase
    let action: WorkspaceAction
    let completed: () -> Void
    @Environment(\.dismiss) var dismiss
    @State private var text = ""
    @State private var error = ""
    @State private var sending = false
    @State private var signature = SignaturePad.Signature()
    @State private var outcome = false
    private var publishing: Bool { action == .publish || action == .republish }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:18) {
                    Text(phase.label).font(.subheadline).foregroundStyle(Color.deskBlue)
                    Text(phase.title).font(.title2.bold())
                    if action == .agree {
                        Text("确认本企业的两期安排和约定应付 ¥20,000。双方确认同一版本后，还需满足启动条件。")
                    } else if action == .approveTask || action == .repeatTest {
                        Text(action == .approveTask ? "通过后，执行人可以准备正式交付。" : "将异常样例退给执行人整改复测。")
                    } else {
                        Text(phase.requirement).font(.subheadline)
                        if publishing || action == .relay {
                            if let doc = phase.records.last {
                                Text(doc.title).font(.headline)
                                Text(doc.body).textSelection(.enabled)
                            }
                            if let copy = phase.copies.last {
                                Text(copy.detail).foregroundStyle(Color.deskRed)
                            }
                        }
                        Text(action.label).font(.headline)
                        TextField("请填写内容",text:$text,axis:.vertical)
                            .lineLimit(4...12).padding(14)
                            .background(Color.deskWash,in:RoundedRectangle(cornerRadius:12))
                        if publishing {
                            Text("企业仅收到上方正文。内部审核意见和原稿附件由有解保留。")
                                .font(.footnote).foregroundStyle(.secondary)
                            Button("填入示例说明") {
                                text = phase.title + "已完成。异常记录由经办人核对，复核结果已留档。"
                            }
                        } else if !action.example.isEmpty {
                            Button("填入示例意见") { text = action.example }
                        }
                    }
                    if !error.isEmpty { Text(error).foregroundStyle(Color.deskRed) }
                    if action == .accept {
                        Text("验收签名").font(.headline)
                        SignaturePad(signature:$signature,prompt:"在此签名确认验收")
                        if signature.isEmpty {
                            Text("签名后长按确认验收。").font(.footnote).foregroundStyle(.secondary)
                        }
                        HoldToConfirm("长按确认验收",systemImage:"seal",tint:Color.yjOrange,committedTitle:"已验收") {
                            submit()
                        }.disabled(signature.isEmpty || sending)
                    } else if publishing {
                        HoldToConfirm("长按封印转交",systemImage:"seal",tint:Color.yjOrange,committedTitle:"已封印") {
                            submit()
                        }.disabled(sending)
                    } else {
                        Button(action.rawValue) { submit() }
                            .buttonStyle(DeskActionStyle()).disabled(sending)
                    }
                }.padding(21)
            }.scrollDismissesKeyboard(.interactively)
                .navigationTitle(action.rawValue).navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement:.cancellationAction) { Button("取消") { dismiss() } } }
        }.tint(Color.yjBlue)
        .sheet(isPresented:$outcome,onDismiss:{ dismiss() }) {
            OutcomeScreen(outcome:.success,
                          title:action == .accept ? "验收通过" : "已封印转交",
                          message:phase.label + " · " + phase.title,
                          primaryTitle:"完成",
                          primaryAction:{ outcome = false })
        }
    }

    private func submit() {
        guard !sending else { return }
        sending = true
        if let issue = store.book.handle(action,role:role,phase:phase,text:text) {
            error = issue
            sending = false
        } else {
            completed()
            if action == .accept || publishing {
                outcome = true
            } else {
                dismiss()
            }
        }
    }
}
