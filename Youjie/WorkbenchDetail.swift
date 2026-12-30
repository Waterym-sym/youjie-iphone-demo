import SwiftUI
import PDFKit

struct WBDetailScreen:View {
    @EnvironmentObject private var session:WBSession
    let route:WBRoute
    @State private var location:WBLocation?
    @State private var detail:WBDetail?
    @State private var issue = ""
    @State private var attempt = 0
    @State private var operation = UUID()
    @State private var expanded = Set<Int>()
    private var theme:AppRole {
        switch detail?.flow?.viewer ?? detail?.record.projectRole {
        case "enterprise": return .enterprise
        case "fde": return .fde
        case "operator","admin","staff": return .internalTeam
        default: return session.theme
        }
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:15) {
                if let d = detail, let location {
                    header(d)
                    if let flow = d.flow {
                        if !flow.sign.isEmpty {
                            VStack(alignment:.leading,spacing:10) {
                                Text("合作安排").font(.headline)
                                ForEach(flow.sign,id:\.nodeKey) { s in
                                    HStack {
                                        Text(s.party == "fde" ? "承接方" : "需求方")
                                        Spacer()
                                        StatusStamp(role:theme,text:s.state == "done" ? "已确认" : (s.mine ? "待我确认" : "待确认"))
                                    }
                                }
                            }.paper()
                        }
                        if !flow.phases.isEmpty {
                            HStack {
                                Text("分期交付").font(.headline)
                                Spacer()
                                Text(flow.acceptance ?? "共 \(flow.phases.count) 期").font(.footnote).foregroundStyle(theme.ink)
                            }
                            ForEach(flow.phases,id:\.no) { phase in phasePanel(phase) }
                        }
                    } else if d.record.kind == "projects" {
                        Text("此项目没有分期视图，请在网页版查看原有阶段记录。").font(.footnote).paper()
                    }
                    if let events = d.history, !events.isEmpty {
                        DisclosureGroup("办理记录 · \(events.count)") {
                            ForEach(events.indices,id:\.self) { i in
                                let event = events[i]
                                VStack(alignment:.leading,spacing:5) {
                                    Text(event.action).font(.subheadline.bold())
                                    Text(WBDate.format(event.at)).font(.caption).foregroundStyle(Color.pageMuted)
                                    if let note = event.note, !note.isEmpty { Text(note).font(.footnote) }
                                }.frame(maxWidth:.infinity,alignment:.leading).padding(.top,10)
                            }
                        }.paper()
                    }
                    if let url = URL(string:location.webPath,relativeTo:WorkbenchAPI.origin)?.absoluteURL {
                        Link(destination:url) {
                            Label("在网页工作台查看或办理",systemImage:"arrow.up.right.square").frame(maxWidth:.infinity,minHeight:50)
                                .foregroundStyle(Color.white).background(Color.pine,in:RoundedRectangle(cornerRadius:17))
                        }
                        Text("网页需要独立登录。返回后将重新核对权限。").font(.caption).foregroundStyle(Color.pageMuted)
                    }
                } else if !issue.isEmpty {
                    WBProblem(text:issue) { attempt += 1 }
                } else { ProgressView("加载最新记录").frame(maxWidth:.infinity,minHeight:160) }
            }.frame(maxWidth:550,alignment:.leading).padding(18)
        }
        .background(theme.canvas.ignoresSafeArea())
        .navigationTitle("业务详情").navigationBarTitleDisplayMode(.inline).toolbar(.visible,for:.navigationBar)
        .toolbar { ToolbarItem(placement:.topBarTrailing) {
            Button("刷新",systemImage:"arrow.clockwise") { attempt += 1 }
        } }
        .refreshable { await load() }
        .task(id:attempt) { await load() }
        .tint(theme.ink)
    }
    func header(_ d:WBDetail)->some View {
        VStack(alignment:.leading,spacing:10) {
            HStack {
                Text([d.record.number,d.record.roleLabel].compactMap{$0}.joined(separator:" · ")).font(.caption)
                Spacer()
                StatusStamp(role:theme,text:d.record.stateLabel,warn:d.record.status == "paused")
            }
            Text(d.record.title).font(.title2.bold())
            if let reason = d.data?.pauseReason,!reason.isEmpty { Text(reason).foregroundStyle(Color.deskRed) }
            if let info = d.record.summary ?? d.data?.terms?.scope,!info.isEmpty { Text(info).font(.subheadline) }
            if let turn = d.record.turnLabel { Text(turn).font(.subheadline.bold()).foregroundStyle(theme.ink) }
            if let step = d.record.nextStep { Text(step).font(.footnote) }
            if let updated = d.record.updatedAt {
                Text("更新于 " + WBDate.format(updated)).font(.caption).foregroundStyle(Color.pageMuted)
            }
        }.paper(17,21,theme.mist)
    }
    func phasePanel(_ phase:WBPhase)->some View {
        let binding = Binding(get:{ expanded.contains(phase.no) },set:{ value in
            if value { expanded.insert(phase.no) } else { expanded.remove(phase.no) }
        })
        return DisclosureGroup(isExpanded:binding) {
            VStack(alignment:.leading,spacing:12) {
                if let standard = phase.acceptance, !standard.isEmpty {
                    Text("验收要求").font(.footnote.bold())
                    Text(standard).font(.subheadline)
                }
                ForEach(phase.nodes,id:\.nodeKey) { node in
                    Divider()
                    WBNodePanel(node:node,role:theme,highlighted:location?.node == node.nodeKey)
                }
            }.frame(maxWidth:.infinity,alignment:.leading).padding(.top,9)
        } label:{
            VStack(alignment:.leading,spacing:6) {
                Text(phase.label + " · " + phase.name).font(.headline).foregroundStyle(Color.pageInk)
                Text([phase.summary,WBDate.format(phase.dueAt)].filter{!$0.isEmpty}.joined(separator:" · "))
                    .font(.caption).foregroundStyle(Color.pageMuted)
            }.frame(minHeight:44)
        }.paper(16,20)
    }
    @MainActor func load() async {
        let token = UUID()
        operation = token
        issue = ""; detail = nil; location = nil
        do {
            try await session.validate()
            var item = route.item
            if route.isMessage { item = try await session.api.target(item.id) }
            guard !item.manage || session.context.staff else { throw WBFailure.forbidden }
            let value = try await session.api.detail(item)
            guard token == operation else { return }
            let parts = value.flow?.phases ?? []
            let selected = parts.first { part in part.nodes.contains { $0.nodeKey == item.node } }
                ?? parts.first { $0.nodes.contains { $0.mine } }
                ?? parts.first { $0.state == "current" } ?? parts.first
            expanded = Set([selected?.no].compactMap{$0})
            location = item
            detail = value
            #if DEBUG && targetEnvironment(simulator)
            workbenchFixtureLoaded("detail-" + (value.flow?.viewer ?? "none"))
            #endif
        } catch {
            if token == operation && !Task.isCancelled { issue = session.failure(error) }
        }
    }
}

private struct WBNodePanel:View {
    let node:WBNode
    let role:AppRole
    let highlighted:Bool
    var body:some View {
        VStack(alignment:.leading,spacing:9) {
            HStack {
                Text(node.title).font(.subheadline.bold())
                Spacer()
                StatusStamp(role:role,text:node.caption,warn:node.state == "returned")
            }
            if node.waitingLabel != node.caption {
                Text(node.waitingLabel).font(.footnote.weight(.medium)).foregroundStyle(role.ink)
            }
            if let body = node.body, !body.isEmpty { Text(body).textSelection(.enabled) }
            ForEach(node.notes.indices,id:\.self) { i in
                Text(node.notes[i].label + " · " + node.notes[i].text).font(.footnote)
            }
            attachments(node.files)
            if let versions = node.versions,!versions.isEmpty {
                DisclosureGroup("交接版本 · \(versions.count)") {
                    ForEach(versions.indices.reversed(),id:\.self) { i in
                        let v = versions[i]
                        VStack(alignment:.leading,spacing:7) {
                            Text("第 \(v.round) 轮 · " + WBDate.format(v.at)).font(.caption.bold())
                            if let body = v.body,!body.isEmpty { Text(body).font(.footnote) }
                            if let note = v.receiverNote,!note.isEmpty { Text(note).font(.footnote) }
                            attachments(v.files)
                        }.frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,8)
                    }
                }.font(.footnote)
            }
        }.padding(highlighted ? 10 : 0).background(highlighted ? role.mist : Color.clear,in:RoundedRectangle(cornerRadius:12))
    }
    func attachments(_ files:[WBFile])->some View {
        ForEach(files,id:\.href) { file in
            NavigationLink(destination:WBPreview(file:file)) {
                Label(file.name,systemImage:"paperclip").font(.subheadline).frame(minHeight:44)
            }
        }
    }
}

private struct WBPreview:View {
    let file:WBFile
    @EnvironmentObject private var session:WBSession
    @State private var pdf:PDFDocument?
    @State private var image:UIImage?
    @State private var issue = ""
    @State private var retry = 0
    var body:some View {
        Group {
            if let pdf { WBPDF(document:pdf) }
            else if let image { Image(uiImage:image).resizable().scaledToFit().padding() }
            else if !issue.isEmpty { WBProblem(text:issue) { retry += 1 }.padding() }
            else { ProgressView("正在核对文件权限") }
        }
        .navigationTitle(file.name).navigationBarTitleDisplayMode(.inline).toolbar(.visible,for:.navigationBar)
        .task(id:retry) {
            issue = ""
            do {
                let (data,type) = try await session.api.attachment(file)
                if type == "application/pdf",let doc = PDFDocument(data:data), !doc.isLocked,doc.pageCount > 0 { pdf = doc }
                else if type != "application/pdf",let decoded = UIImage(data:data) { image = decoded }
                else { throw WBFailure.file }
            } catch {
                if !Task.isCancelled { issue = session.failure(error) }
            }
        }
    }
}
private struct WBPDF:UIViewRepresentable {
    let document:PDFDocument
    func makeUIView(context:Context)->PDFView {
        let view = PDFView()
        view.document = document
        view.autoScales = true
        return view
    }
    func updateUIView(_ view:PDFView,context:Context) {}
}
