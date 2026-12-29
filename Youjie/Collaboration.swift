import Foundation

struct EnterpriseCopy: Codable {
    enum Decision: String, Codable {
        case pending = "待验收", changes = "要求修改", accepted = "已验收"
    }
    let source: Int
    let body: String
    var decision: Decision = .pending
    var reply = ""
}

struct WorkspaceNotice: Codable, Identifiable {
    var id = UUID()
    let role: AppRole
    let stage: Int
    let title: String
    var read = false
}

enum WorkspaceAction: String, Identifiable {
    case approveTask = "通过任务复核"
    case repeatTest = "退回复测"
    case approve = "审核通过"
    case reject = "退回补交"
    case publish = "整理并转交"
    case republish = "整理后重新转交"
    case relay = "转达 FDE 修改"
    case accept = "确认本期验收"
    case change = "提出修改"
    case agree = "确认本方安排"
    var id: String { rawValue }
    var label: String {
        switch self {
        case .publish, .republish: return "发给企业的正式正文"
        case .relay, .reject: return "发给 FDE 的补交要求"
        case .change: return "给有解的修改意见"
        case .accept: return "验收意见"
        case .approve: return "内部审核意见"
        default: return ""
        }
    }
    var example: String {
        switch self {
        case .approve: return "已核对交付范围及验证记录。"
        case .reject: return "请附异常数据复测结果与人工复核记录。"
        case .relay: return "请补充异常单据的人工接手条件与复测依据。"
        case .change: return "请在结论中说明哪些异常需要人工复核。"
        case .accept: return "已按本期要求核对，验收通过。"
        default: return ""
        }
    }
}

struct ReviewRecord: Identifiable {
    let id: Int
    let title: String
    let body: String
    let detail: String
}

// Only the role-specific projection is rendered in the two recipient workspaces.
struct WorkspacePhase: Identifiable {
    let id: Int
    let project: String
    let title: String
    let label: String
    let requirement: String
    let status: String
    let actions: [WorkspaceAction]
    let records: [ReviewRecord]
    let copies: [ReviewRecord]
    let taskEvidence: [String]
    let token: String
    let completed: Bool
    let locked: Bool
    var mine: Bool { !actions.isEmpty }
}

extension FieldBook {
    mutating func post(_ role: AppRole, _ index: Int, _ title: String) {
        workspaceNotices.insert(WorkspaceNotice(role:role,stage:index,title:title),at:0)
    }

    mutating func submitStage(_ index: Int, token: String) -> String? {
        guard stages.indices.contains(index) else { return "项目不存在。" }
        let disconnected = offline
        if let error = stages[index].send(token,offline:disconnected) { return error }
        let stage = stages[index]
        notify(stage.title + "已提交 v\(stage.docs.count)",.track,index)
        post(.internalTeam,index,"成果 v\(stage.docs.count) 待审核")
        return nil
    }

    private func permitted(_ role: AppRole, _ stage: FieldStage) -> [WorkspaceAction] {
        if role == .enterprise {
            if stage.id == 3 && !enterpriseConfirmed && [.pending,.wait].contains(stage.state) { return [.agree] }
            return stage.state == .forward && stage.enterpriseCopies.last?.decision == .pending ? [.accept,.change] : []
        }
        guard role == .internalTeam else { return [] }
        if stage.state.active && stage.step == .review && stage.owner == 0 {
            return [.approveTask,.repeatTest]
        }
        guard !stage.docs.isEmpty else { return [] }
        switch stage.state {
        case .review: return [.approve,.reject]
        case .passed: return [.publish]
        case .feedback: return [.republish,.relay]
        default: return []
        }
    }

    private func status(_ stage: FieldStage, role: AppRole) -> String {
        let enterprise = role == .enterprise
        switch stage.state {
        case .pending, .wait:
            if enterpriseConfirmed { return "企业已确认，等待 FDE" }
            if enterprise { return "待确认安排" }
            return stage.state == .pending ? "等待双方确认" : "等待企业确认"
        case .declined: return enterprise ? "有解正在协调" : "需管理员协调"
        case .fund: return "等待启动条件"
        case .paid,.accepted: return "本期已验收"
        case .forward: return enterprise ? "待我验收" : "等待企业验收"
        case .feedback: return enterprise ? "等待有解处理" : "处理企业修改"
        case .locked: return "未开放"
        default: break
        }
        if enterprise {
            return stage.enterpriseCopies.isEmpty ? "有解准备交付中" : "有解处理中"
        }
        if stage.state.active && stage.step == .review && stage.owner == 0 { return "现场任务待复核" }
        switch stage.state {
        case .review: return "审核成果 v\(stage.docs.count)"
        case .passed: return "待转交企业"
        case .returned: return "等待 FDE 补交"
        default: return "等待 FDE 提交"
        }
    }

    func workspace(_ role: AppRole) -> [WorkspacePhase] {
        guard role != .fde else { return [] }
        return stages.map { stage in
            let internalView = role == .internalTeam
            let actions = permitted(role,stage)
            let documents: [ReviewRecord] = internalView ? stage.docs.enumerated().map { offset, doc in
                let title = "FDE 成果 v\(offset+1)"
                let review = stage.reviewNotes[offset+1] ?? ""
                let details = [doc.file,doc.link,review,doc.comment].filter { !$0.isEmpty }
                return ReviewRecord(id:offset,title:title,body:doc.body,detail:details.joined(separator:"\n"))
            } : []
            let copies = stage.enterpriseCopies.enumerated().map { offset, copy in
                let origin = internalView ? " · 依据 v\(copy.source)" : ""
                let title = "企业版 \(offset+1)" + origin
                let details = [copy.decision.rawValue,copy.reply].filter { !$0.isEmpty }
                return ReviewRecord(id:offset,title:title,body:copy.body,detail:details.joined(separator:"\n"))
            }
            var evidence = [String]()
            if actions.contains(.approveTask) {
                evidence = [stage.survey] + stage.journals + stage.repairs
                if stage.last { evidence.append(stage.training) }
            }
            let token = "\(stage.revision)/\(stage.state.rawValue)/\(stage.enterpriseCopies.count)/\(version)/\(enterpriseConfirmed)/\(stage.step.rawValue)"
            return WorkspacePhase(id:stage.id,project:stage.project,title:stage.title,label:stage.label,
                requirement:stage.standard,status:status(stage,role:role),actions:actions,
                records:documents,copies:copies,taskEvidence:evidence,token:token,
                completed:[.accepted,.paid].contains(stage.state),locked:stage.state == .locked)
        }
    }

    mutating func handle(_ action: WorkspaceAction, role: AppRole, phase: WorkspacePhase, text: String) -> String? {
        guard let current = workspace(role).first(where: { $0.id == phase.id }),
              current.token == phase.token, current.actions.contains(action) else {
            return "进度或权限已变化，请返回查看最新记录。"
        }
        let body = text.deskTrimmed
        if !action.label.isEmpty && body.isEmpty { return "请填写\(action.label)。" }
        let index = phase.id
        var stage = stages[index]
        let count = stage.docs.count
        switch action {
        case .agree:
            enterpriseConfirmed = true
            if stage.state == .wait { stage.state = .fund }
            post(.internalTeam,index,"企业已确认合作安排 v\(version)")
            post(.enterprise,index,"本方安排已确认")
            notify("企业已确认合作安排",.terms,index)
        case .approveTask,.repeatTest:
            stage.verify(byTeam:false,pass:action == .approveTask)
            notify(action == .approveTask ? "任务复核通过" : "请复测异常样例",.work,index)
        case .approve:
            stage.reviewNotes[count] = body
            stage.state = .passed
            stage.trail.append("成果 v\(count) 审核通过")
            notify("成果审核通过",.track,index)
        case .reject,.relay:
            stage.docs[count-1].comment = body
            stage.draft = FieldDocument(body:stage.docs[count-1].body)
            stage.state = .returned
            if stage.id == 1 && stage.step == .open {
                stage.round += 1
            } else {
                stage.rework()
            }
            stage.trail.append("v\(count) 退回 · " + body)
            notify("成果 v\(count) 需要补交",.compare,index)
        case .publish,.republish:
            stage.enterpriseCopies.append(EnterpriseCopy(source:count,body:body))
            stage.state = .forward
            stage.trail.append("有解已向企业交付")
            post(.enterprise,index,"企业版 \(stage.enterpriseCopies.count) 待验收")
            notify("有解已转交本期成果",.track,index)
        case .accept,.change:
            let last = stage.enterpriseCopies.count - 1
            stage.enterpriseCopies[last].reply = body
            stage.enterpriseCopies[last].decision = action == .accept ? .accepted : .changes
            stage.state = action == .accept ? .accepted : .feedback
            post(.internalTeam,index,action == .accept ? "本期已验收" : "企业提出修改")
            post(.enterprise,index,action == .accept ? "已确认本期验收" : "修改意见已交有解")
            if action == .accept {
                stage.trail.append("企业确认验收")
                notify("本期已验收，等待尾款登记",.phase,index)
            }
        }
        stages[index] = stage
        return nil
    }

    // Fixtures for admin-only events outside the mobile review flow.
    mutating func simulateRegistration(_ index: Int) {
        guard stages.indices.contains(index) else { return }
        let stage = stages[index]
        switch stage.state {
        case .fund:
            stages[index].state = .ready
            stages[index].trail.append("启动款已登记")
        case .accepted:
            stages[index].state = .paid
            stages[index].trail.append("尾款已登记")
            if !stage.last { stages[index+1].state = .ready }
        default: return
        }
        notify(stages[index].trail.last ?? "登记完成",.phase,index)
        post(.internalTeam,index,"本期办理进度已更新")
    }

    mutating func replaceOffer() {
        guard [.pending,.declined,.wait].contains(stages[3].state) else { return }
        version += 1
        enterpriseConfirmed = false
        response = ""
        stages[3].state = .pending
        selected = selected >= 3 ? 1 : selected
        notify("合作安排已更新",.terms,3)
        post(.enterprise,3,"请确认新版安排 v\(version)")
        post(.internalTeam,3,"管理员更新了安排")
    }
}
