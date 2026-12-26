import SwiftUI

extension FDEHome {
    var projectContent: some View {
        VStack(alignment:.leading,spacing:0) {
            VStack(alignment:.leading,spacing:0) {
                HStack {
                    heading("项目")
                    Spacer()
                    tool("square.3.layers.3d","切换项目") { state.open(.list) }
                }
                Text("示例园区").font(.title2.bold()).padding(.top,23)
                Label("示例城市 · 驻场交付",systemImage:"mappin.and.ellipse")
                    .font(.footnote.weight(.medium)).foregroundStyle(Color.fdeMuted).padding(.top,7)
            }.padding(.bottom,113)
            .background(alignment:.bottom) {
                Image(decorative:"ParkView").resizable().scaledToFit()
                    .opacity(scheme == .dark ? 0.5 : 1)
                    .mask(RadialGradient(colors:[.clear,.black],center:UnitPoint(x:0.17,y:0.47),startRadius:69,endRadius:156))
                    .offset(y:25).padding(.horizontal,-20)
            }
            VStack(spacing:18) {
                HStack { Text("交付进度").font(.headline); Spacer(); Text("共 3 期").font(.footnote).foregroundStyle(Color.fdeMuted) }
                HStack(spacing:0) {
                    ForEach(0..<3,id:\.self) { i in phaseButton(i) }
                }.background(alignment:.top) {
                    GeometryReader { geo in
                        HStack(spacing:0) {
                            Rectangle().fill(Color.fdeAccent.opacity(0.7))
                            Rectangle().fill(Color.fdeMuted.opacity(0.17))
                        }.frame(height:3).padding(.horizontal,geo.size.width/6).offset(y:12)
                    }
                }
            }.padding(18).fdePanel()
            HStack {
                groupTitle(["第一期成果","第二期成果","第三期成果"][state.phase])
                Spacer()
                if state.phase == 1 {
                    Button { state.open(.versions) } label: {
                        Label("版本记录",systemImage:"clock.arrow.circlepath")
                            .font(.footnote).foregroundStyle(Color.fdeMuted).frame(minHeight:44)
                    }
                }
            }.padding(.top,14).padding(.bottom,7)
            if state.phase == 1 {
                VStack(alignment:.leading,spacing:14) {
                    HStack {
                        Text(state.sent ? "已提交补件" : "有解退回意见").font(.headline)
                        Spacer()
                        Text(state.sent ? "审核中" : "待补件").font(.caption.bold()).padding(.horizontal,9).padding(.vertical,5)
                            .foregroundColor(state.sent ? .fdeAccent : .fde(0xac400e,night:0xffaf76))
                            .background((state.sent ? Color.blue : .orange).opacity(0.12),in:RoundedRectangle(cornerRadius:8))
                    }
                    Text(state.sent ? "材料已交给有解，审核通过后再转交企业。" : "请补充异常样例和复核记录。").font(.subheadline).foregroundStyle(Color.fdeMuted)
                    file(.versions,"v\(state.version) · " + (state.sent ? "已提交" : "已退回"))
                    Button { state.open(.delivery) } label: {
                        Label(state.sent ? "查看提交记录" : "补交材料",systemImage:state.sent ? "clock" : "square.and.arrow.up")
                    }.buttonStyle(FDEPrimary())
                }.padding(17).fdePanel()
            } else if state.phase == 0 {
                row(.payment,"creditcard","调研报告已验收","查看本方收款登记",.teal).fdePanel()
            } else { empty("暂未开始","第二期完成后，等待平台安排。").fdePanel() }
        }
    }
    func phaseButton(_ i:Int) -> some View {
        let active = state.phase == i
        return Button { state.phase = i } label: {
            VStack(spacing:6) {
                ZStack {
                    Circle().fill(active || i == 0 ? Color.fde(0x2864ef) : .fdeBase)
                    if i == 0 { Image(systemName:"checkmark").foregroundStyle(.white) }
                    else { Text("0\(i+1)").foregroundColor(active ? .white : .fdeMuted) }
                }.font(.caption.bold()).frame(width:26,height:26)
                .background(Circle().fill(active ? Color.fde(0xdceaff) : .fdeCard).padding(-4))
                Text(["调研梳理","报表验证","上线交接"][i]).font(.subheadline.weight(.semibold)).foregroundColor(active ? .fdeAccent : .fdeText)
                Text(["已验收",state.sent ? "审核中" : "待补件","未开始"][i]).font(.caption)
                    .foregroundColor(i == 1 && !state.sent ? .fde(0xb34412,night:0xffb57c) : .fdeMuted)
            }.frame(maxWidth:.infinity).contentShape(Rectangle())
        }.accessibilityAddTraits(active ? .isSelected : [])
    }
    var opportunity: some View {
        VStack(alignment:.leading,spacing:15) {
            HStack { heading("机会"); Spacer(); tool("questionmark.circle","合作说明") { state.open(.help) } }
            HStack(spacing:26) {
                filterButton(state.pending ? "待响应  1" : "待响应",false,$state.responded)
                filterButton(state.pending ? "已响应" : "已响应  1",true,$state.responded)
            }
            if state.pending != state.responded {
                VStack(spacing:0) {
                    ticketHeader
                    VStack(spacing:0) {
                        Path { p in p.move(to:.zero); p.addLine(to:CGPoint(x:600,y:0)) }
                            .stroke(Color.fdeMuted.opacity(0.32),style:StrokeStyle(lineWidth:2,dash:[5,5]))
                            .frame(height:2).clipped().padding(.bottom,10)
                        field("驻场地点","示例城市 · 示范区")
                        field("承接方式","团队驻场")
                        field("项目周期","6 周 · 分 2 期交付")
                        field("预计启动","2027 年 1 月 5 日")
                        Divider().padding(.vertical,14)
                        HStack {
                            VStack(alignment:.leading,spacing:4) {
                                Text("本方约定金额").font(.footnote).foregroundStyle(Color.fdeMuted)
                                Text(state.fee).font(.title.bold()).monospacedDigit()
                            }
                            Spacer()
                            Image(systemName:"barcode").resizable().frame(width:78,height:34).accessibilityHidden(true)
                        }
                        Button { state.open(.terms) } label: {
                            HStack {
                                Text(state.pending ? "查看合作安排" : state.decision.rawValue)
                                if state.pending { Image(systemName:"arrow.right") }
                            }
                        }.buttonStyle(FDEPrimary()).padding(.top,17)
                    }.padding(.horizontal,21).padding(.bottom,20)
                }.background(Color.fdeCard).clipShape(FDETicket(),style:FillStyle(eoFill:true))
                    .shadow(color:.black.opacity(0.07),radius:12,y:5)
                Label(state.pending ? "双方确认同一版安排后，由有解启动项目" : "等待有解更新后续安排",systemImage:"checkmark.shield")
                    .font(.caption).foregroundStyle(Color.fdeMuted).frame(maxWidth:.infinity)
            } else {
                empty(state.pending ? "暂无已响应的邀请" : "暂无待响应的邀请","有解指派的合作邀请会显示在这里。").fdePanel()
            }
        }
    }
    var ticketHeader: some View {
        VStack(alignment:.leading,spacing:0) {
            Label("有解 · 合作邀请",systemImage:"square.on.circle.fill").font(.footnote.bold())
            Text("示例项目 B").font(.title2.bold()).padding(.top,19)
            Text("对账流程与交付验证").font(.footnote).padding(.top,5)
            Spacer()
            Text("FDE — 0261  /  V3").font(.system(.caption,design:.monospaced).bold())
        }.foregroundStyle(Color.fde(0x442517)).padding(20)
            .frame(maxWidth:.infinity,alignment:.leading).frame(height:192)
            .background(alignment:.trailing) { Image(decorative:"OfferPlane").resizable().scaledToFit() }
            .background(LinearGradient(colors:[.fde(0xffefe0),.fde(0xffe0bf),.fde(0xffb273)],startPoint:.leading,endPoint:.trailing))
    }
    var messages: some View {
        VStack(alignment:.leading,spacing:15) {
            HStack {
                heading("消息")
                Spacer()
                Button("全部已读") { state.markAll() }.font(.subheadline).foregroundStyle(Color.fdeAccent).frame(minHeight:44)
            }
            HStack(spacing:25) {
                filterButton("全部",false,$state.onlyUnread)
                filterButton("未读 \(state.unread.count)",true,$state.onlyUnread)
            }
            VStack(spacing:0) {
                if !state.onlyUnread || state.unread.contains(.delivery) {
                    row(.delivery,"doc.text",state.sent ? "补交材料已提交" : "请补充报表异常样例",state.sent ? "示例园区 · 已提交" : "示例园区 · 09:20",message:true)
                }
                if !state.onlyUnread || state.unread.contains(.terms) {
                    row(.terms,"paperplane",state.pending ? "收到新的合作邀请" : state.decision.rawValue,"示例项目 B · 08:45",.orange,message:true)
                }
                if !state.onlyUnread || state.unread.contains(.payment) {
                    row(.payment,"creditcard","第一期尾款已登记","示例园区 · 昨天",.teal,message:true)
                }
                if state.onlyUnread && state.unread.isEmpty { empty("没有未读消息","你已看过所有项目动态。") }
            }.fdePanel()
        }
    }
    var eye: some View {
        Button { state.masked.toggle() } label: {
            Image(systemName:state.masked ? "eye.slash" : "eye").frame(width:44,height:44)
                .background(Color.gray.opacity(0.17),in:Circle())
        }.accessibilityLabel(state.masked ? "显示金额" : "隐藏金额")
    }
    var profile: some View {
        VStack(alignment:.leading,spacing:16) {
            heading("我的")
            HStack(spacing:16) {
                Image(systemName:"square.on.circle.fill").font(.title).foregroundStyle(.white)
                    .frame(width:60,height:60).background(.blue.gradient,in:RoundedRectangle(cornerRadius:21))
                VStack(alignment:.leading,spacing:5) {
                    groupTitle("有解 FDE")
                    Text("交付工程师 · 演示账号").font(.footnote).foregroundStyle(Color.fdeMuted)
                }
            }
            VStack(alignment:.leading,spacing:8) {
                HStack { Text("本方已登记收款（元）").font(.subheadline); Spacer(); eye }
                Text(state.received).font(.largeTitle.bold()).monospacedDigit()
                Button("收款记录  ›") { state.open(.payment) }.font(.subheadline).frame(minHeight:44)
            }.foregroundStyle(.white).padding(.horizontal,21).padding(.vertical,14)
                .background { Image(decorative:"FineWaves").resizable() }
                .background(LinearGradient(colors:[.fde(0x102343),.fde(0x22478a)],startPoint:.leading,endPoint:.trailing))
                .clipShape(RoundedRectangle(cornerRadius:25))
            groupTitle("工作信息")
            VStack(spacing:0) {
                row(.bio,"person","我的资料","驻场和交付方向")
                row(.terms,"paperplane","合作安排","示例项目 B",.orange)
                row(.payment,"creditcard","本方结算","查看项目款项登记",.teal)
            }.fdePanel()
            HStack {
                Button("重置演示数据") { state.open(.reset) }.foregroundStyle(Color.fdeAccent)
                Spacer()
                Button("退出登录",action:logout).foregroundStyle(.red)
            }.font(.subheadline).frame(minHeight:44).padding(.horizontal,12)
        }
    }
}
