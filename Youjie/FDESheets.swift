import SwiftUI

extension FDEHome {
    var sheetBody: some View {
        VStack(spacing:12) {
            HStack {
                groupTitle(state.sheet?.title ?? "")
                Spacer()
                tool("xmark","关闭") { state.sheet = nil }
            }
            ScrollView(showsIndicators:false) {
                VStack(alignment:.leading,spacing:14) {
                    if let target = state.sheet {
                        switch target {
                        case .delivery,.verify,.draft,.versions,.success: deliverySheet(target)
                        case .decline,.terms,.help: invitationSheet(target)
                        default: extras(target)
                        }
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).padding(.bottom,22)
            }
        }.font(.body).foregroundStyle(Color.fdeText).buttonStyle(.plain)
            .padding(.horizontal,21).padding(.top,18).background(Color.fdeCard.ignoresSafeArea())
            .presentationDetents([.fraction(0.65),.large]).presentationDragIndicator(.visible)
    }
    func next(_ title:String,_ target:FDESheet? = nil) -> some View {
        Button(title) {
            if let target { state.open(target) } else { state.sheet = nil }
        }.buttonStyle(FDEPrimary())
    }
    func timeline(_ title:String,_ subtitle:String) -> some View {
        HStack(alignment:.top,spacing:12) {
            Circle().fill(Color.fdeAccent).frame(width:9,height:9).padding(.top,6)
            VStack(alignment:.leading,spacing:4) {
                Text(title).font(.headline)
                Text(subtitle).font(.footnote).foregroundStyle(Color.fdeMuted)
            }
        }.padding(.vertical,6)
    }
    @ViewBuilder func deliverySheet(_ target:FDESheet) -> some View {
        Text("示例园区 · 第二期 · 报表验证").font(.footnote).foregroundStyle(Color.fdeMuted)
        switch target {
        case .delivery:
            Text("有解退回了 v2。请补充异常数据样例，并附上复核记录。")
            file(.draft,"待提交 · 示例草稿")
            Text("提交后将生成 v3，由有解先审核。企业暂时看不到这份材料。").font(.subheadline)
            FDEHold(submit:{ state.submit() },alternative:{ state.open(.verify) })
            Button("改用点按确认") { state.open(.verify) }.foregroundStyle(Color.fdeAccent).frame(maxWidth:.infinity,minHeight:44)
            Text("仅模拟提交，不会发送真实文件").font(.footnote).foregroundStyle(Color.fdeMuted).frame(maxWidth:.infinity)
        case .draft:
            Text("示例草稿 · 待提交")
            field("异常样例","重复订单 2 条")
            field("复核结果","去重后汇总一致")
            next("返回补交",.delivery)
        case .verify:
            Text("报表验证记录.pdf 将作为 v3 交给有解审核。本次仅使用示例草稿。")
            Button("确认提交") { state.submit() }.buttonStyle(FDEPrimary())
            Button("返回核对") { state.open(.delivery) }.frame(maxWidth:.infinity,minHeight:44)
        case .versions:
            if state.sent { timeline("v3 · 等待有解审核","已补充异常样例与复核记录。") }
            timeline("v2 · 有解退回","今天 09:20 · 缺少异常样例与复核记录。")
            timeline("v1 · 初次提交","已归档 · 报表验证记录.pdf")
            if state.sent { next("完成") } else { next("补交材料",.delivery) }
        default:
            empty("v3 已提交给有解","审核通过后，由有解转交企业。")
            next("完成")
        }
    }
    @ViewBuilder func invitationSheet(_ target:FDESheet) -> some View {
        switch target {
        case .decline:
            Text("说明将提交给有解处理，当前安排会保留。")
            TextField("例如，驻场档期与现有项目冲突",text:$state.reason,axis:.vertical)
                .lineLimit(3...6).textFieldStyle(.roundedBorder)
            Button("提交说明") { state.respond(.explained) }.buttonStyle(FDEPrimary()).disabled(!state.canExplain)
            Button("返回合作安排") { state.open(.terms) }.frame(maxWidth:.infinity,minHeight:44)
        case .help:
            Text("这里只有有解指派给你的项目。请先核对驻场地点、工作范围、各期交付内容和本方金额。")
            Text("无法承接时，可以把原因发给有解。说明提交后仍需平台处理。")
            next("知道了")
        default:
            Text("示例项目 B · 合作安排 v3").font(.footnote).foregroundStyle(Color.fdeMuted)
            VStack(spacing:5) {
                field("承接方式","示例城市 · 团队驻场")
                field("第一期","梳理对账流程 · 2 周")
                field("第二期","验证异常处理 · 4 周")
                field("本方约定金额",state.fee)
            }
            if state.pending {
                Text("确认后还需等待企业确认同一版安排，由有解启动项目。").font(.subheadline)
                Button("确认合作安排") { state.respond(.agreed) }.buttonStyle(FDEPrimary())
                Button("说明无法承接") { state.open(.decline) }.foregroundStyle(Color.fdeAccent).frame(maxWidth:.infinity,minHeight:44)
            } else {
                Text(state.decision == .agreed ? "已确认，等待双方确认同一版本，由有解启动。" : "说明已发给有解，等待平台处理。")
                next("完成")
            }
        }
    }
    @ViewBuilder func extras(_ target:FDESheet) -> some View {
        switch target {
        case .list:
            Button {
                state.phase = 1
                state.sheet = nil
            } label: {
                Label("示例园区 · 进行中 · 第二期",systemImage:"folder").frame(minHeight:48)
            }
            row(.terms,"paperplane","示例项目 B",state.decision.rawValue,.orange)
        case .bio:
            field("身份","FDE 交付工程师")
            field("交付方向","数据分析与流程验证")
            field("承接方式","个人及团队驻场")
            Text("这里展示的是模拟档案。").foregroundStyle(Color.fdeMuted)
        case .payment:
            Text("示例园区 · 第一期尾款").font(.footnote)
            HStack { Text("¥"+state.received).font(.title.bold()); Spacer(); eye }
            field("登记状态","已登记")
            field("登记来源","有解线下登记")
            Text("此处仅展示平台登记记录，实际到账请以银行流水为准。").font(.subheadline)
            next("完成")
        case .meeting:
            Text("示例园区 · 模拟日程").font(.footnote)
            field("时间","12 月 24 日 10:30")
            field("地点","园区会议室 2")
            Text("复核报表异常样例，确认下一期上线准备事项。")
            next("完成")
        default:
            Text("模拟交付和合作安排将恢复初始状态。")
            Button("重置演示") { state = FDEModel() }.buttonStyle(FDEPrimary())
            next("取消")
        }
    }
}
