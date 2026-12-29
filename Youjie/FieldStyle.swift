import SwiftUI

extension AppRole {
    private func tone(_ field:Int,_ office:Int,_ buyer:Int,_ dark:Int) -> Color {
        Color.fde(self == .fde ? field : (self == .internalTeam ? office : buyer),night:dark)
    }
    var canvas: Color { tone(0xf1f4f7,0xf2f3ec,0xf7f4ee,0x151a19) }
    var mist: Color { tone(0xe3eaf5,0xe5ecdf,0xf3ead3,self == .fde ? 0x26384a : (self == .internalTeam ? 0x263b32 : 0x403621)) }
    var accent: Color { tone(0x6e8eb1,0x5e8265,0xa58547,self == .fde ? 0xb0cef0 : (self == .internalTeam ? 0xb2d2b3 : 0xe3c889)) }
    var ink: Color { tone(0x365a80,0x395e41,0x795919,self == .fde ? 0xb9d8fc : (self == .internalTeam ? 0xbbdfb7 : 0xf2d391)) }
    var mark: String { self == .fde ? "F" : (self == .internalTeam ? "解" : "企") }
    var area: String { self == .fde ? "FDE 工作区" : (self == .internalTeam ? "运营工作区" : "企业工作区") }
    var scene: String { self == .fde ? "Scenefde" : (self == .internalTeam ? "Sceneinternal" : "Sceneenterprise") }
    var greeting: String { self == .fde ? "奔赴现场，\n把想法落地。" : (self == .internalTeam ? "今天的事，\n今天有解。" : "让每一步，\n都有进展。") }
    var caption: String { self == .fde ? "每一次交付，都有价值。" : (self == .internalTeam ? "先处理最需要你的事项。" : "你的 AI 落地，有解陪伴。") }
    var unit: String { self == .fde ? "项任务" : (self == .internalTeam ? "项待办" : "个在建") }
}
extension Color {
    static let pageInk = Color.fde(0x232a27,night:0xf1f4ee)
    static let pageMuted = Color.fde(0x606963,night:0xbcc8c1)
    static let pageCard = Color.fde(0xfffdfa,night:0x222a28)
    static let pine = Color.fde(0x28322d,night:0x40594c)
}
extension View {
    func paper(_ inset:CGFloat = 14,_ radius:CGFloat = 20,_ fill:Color = .pageCard) -> some View {
        self.padding(inset).frame(maxWidth:.infinity,alignment:.leading)
            .background(fill,in:RoundedRectangle(cornerRadius:radius,style:.continuous))
            .overlay(RoundedRectangle(cornerRadius:radius,style:.continuous).strokeBorder(Color.white.opacity(0.24),lineWidth:0.65).allowsHitTesting(false))
            .shadow(color:.black.opacity(0.026),radius:6,y:4)
    }
}
struct WorkspaceBar: View {
    let role:AppRole
    let count:Int
    let logout:()->Void
    let inbox:()->Void
    @State private var switching = false
    var body: some View {
        HStack {
            Button { switching = true } label:{
                HStack(spacing:7) {
                    Text(role.mark).font(.footnote.bold()).foregroundStyle(.white).frame(width:24,height:24).background(role == .fde ? Color.fde(0x53759d) : (role == .internalTeam ? Color.fde(0x527558) : Color.fde(0x8d6e30)),in:RoundedRectangle(cornerRadius:8))
                    Text(role.area).font(.footnote.weight(.medium))
                    Image(systemName:"chevron.down").font(.caption2.bold())
                }.padding(.horizontal,12).frame(minHeight:44).modifier(FDEGlass())
            }.accessibilityLabel(role.area + "，切换账号")
                .confirmationDialog("切换工作区",isPresented:$switching,titleVisibility:.visible) {
                    Button("返回登录页切换账号",action:logout)
                    Button("取消",role:.cancel) {}
                } message:{ Text("本机项目进度会保留。可通过邮箱登录选择演示账号。") }
            Spacer()
            Button(action:inbox) {
                Image(systemName:"bell").font(.title3).frame(width:44,height:44).modifier(FDEGlass())
                    .overlay(alignment:.topTrailing) {
                        if count > 0 { Circle().fill(Color.fde(0xe59d65)).frame(width:8,height:8).padding(8) }
                    }
            }.accessibilityLabel("消息，\(count) 条未读")
        }.foregroundStyle(Color.pageInk).buttonStyle(.plain)
    }
}
struct PageHeading: View {
    let name:String
    let note:String
    var body: some View {
        VStack(alignment:.leading,spacing:5) {
            Text(name).font(.title.weight(.heavy)).tracking(-0.7).accessibilityAddTraits(.isHeader)
            Text(note).font(.footnote).foregroundStyle(Color.pageMuted)
        }.padding(.vertical,4)
    }
}
struct DayWelcome: View {
    let role:AppRole
    let number:Int
    let hint:String
    let action:()->Void
    @ScaledMetric(relativeTo:.largeTitle) private var digitSize:CGFloat = 62
    @Environment(\.dynamicTypeSize) private var size
    private var totals: some View {
        VStack(alignment:.leading,spacing:6) {
            HStack(alignment:.lastTextBaseline,spacing:5) {
                Text(String(format:"%02d",number)).font(.system(size:digitSize,weight:.heavy,design:.rounded)).tracking(-3).minimumScaleFactor(0.75)
                Text(role.unit).font(.caption.bold()).padding(6).foregroundStyle(role.ink)
                    .background(role.mist,in:RoundedRectangle(cornerRadius:8)).padding(.bottom,6)
            }.accessibilityElement(children:.combine)
            Text(hint).font(.caption).foregroundStyle(Color.pageMuted)
            Button(action:action) {
                HStack(spacing:4) {
                    Text(role == .enterprise ? "查看在建项目" : "查看今日安排")
                    Image(systemName:"chevron.right").font(.caption2.bold())
                }.font(.caption.bold()).padding(.horizontal,13).frame(minHeight:44).modifier(FDEGlass())
            }.buttonStyle(.plain)
        }
    }
    var body: some View {
        VStack(alignment:.leading,spacing:8) {
            Text("12月23日 · 星期三").font(.caption.bold()).foregroundStyle(role.ink)
            Text(role.greeting).font(.title.weight(.heavy)).tracking(-0.8).lineSpacing(2).fixedSize(horizontal:false,vertical:true).accessibilityAddTraits(.isHeader)
            Text(role.caption).font(.footnote).foregroundStyle(Color.pageMuted)
            if size.isAccessibilitySize { totals }
            else {
                HStack(spacing:0) {
                    totals.layoutPriority(1)
                    Spacer(minLength:0)
                    Color.clear.frame(maxWidth:205,minHeight:140).overlay {
                        GeometryReader { geo in
                            Image(role.scene).resizable().scaledToFit()
                                .frame(width:geo.size.width + 20,height:geo.size.height + 44,alignment:.bottomTrailing)
                                .offset(x:-6,y:-44).accessibilityHidden(true)
                        }
                    }
                }.fixedSize(horizontal:false,vertical:true)
            }
        }.frame(maxWidth:.infinity,alignment:.leading).padding(.top,7)
    }
}
struct QuickTile: View {
    let index:Int
    let title:String
    let note:String
    let icon:String
    let press:()->Void
    @Environment(\.dynamicTypeSize) private var size
    private var top:Color { Color.fde([0xffd66a,0x9ac7f9,0xcbb8fc][index]) }
    private var base:Color { Color.fde([0xd79b3a,0x608fcb,0x9886d5][index]) }
    var body: some View {
        Button(action:press) {
            VStack(alignment:.leading,spacing:4) {
                Text(title).font(.footnote.bold()).minimumScaleFactor(0.82)
                Text(note).font(.caption2).foregroundStyle(Color.fde(0x515b54))
                HStack(spacing:1) {
                    Image(systemName:"chevron.right").font(.caption2.bold()).frame(width:21,height:21).background(.white.opacity(0.86),in:Circle())
                    Spacer(minLength:0)
                    Image(systemName:icon).font(.title2.weight(.medium)).foregroundStyle(.white)
                        .frame(width:43,height:40)
                        .background(LinearGradient(colors:[top,base],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:12))
                        .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(.white.opacity(0.5),lineWidth:1.4))
                        .rotationEffect(.degrees(-8)).shadow(color:base.opacity(0.44),radius:4,y:4)
                }.accessibilityHidden(true).padding(.top,3)
            }.foregroundStyle(Color.fde(0x232a27)).multilineTextAlignment(.leading)
                .padding(10).frame(maxWidth:.infinity,minHeight:106,alignment:.leading)
                .background(Color.fde([0xf7edcd,0xdeebf5,0xe7e2f4][index]),in:RoundedRectangle(cornerRadius:19))
                .overlay(RoundedRectangle(cornerRadius:19).strokeBorder(.white.opacity(0.65)))
        }.buttonStyle(.plain)
    }
}
struct QuickStrip<Content:View>: View {
    @Environment(\.dynamicTypeSize) private var size
    @ViewBuilder let content:()->Content
    var body: some View {
        let layout = size >= .xxLarge ? AnyLayout(VStackLayout(spacing:8)) : AnyLayout(HStackLayout(alignment:.top,spacing:8))
        layout { content() }
    }
}

struct StatusStamp: View {
    let role:AppRole
    let text:String
    var warn = false
    var body: some View {
        let warm = warn || ["补交","退回","待审核","冲突","截止","修改"].contains { text.contains($0) }
        Text(text).font(.caption.weight(.semibold)).monospacedDigit()
            .foregroundStyle(warm ? Color.deskRed : role.ink)
            .padding(.vertical,5).padding(.horizontal,8)
            .background(warm ? Color.fde(0xfae8d9,night:0x4c3024) : role.mist,in:RoundedRectangle(cornerRadius:8))
            .fixedSize(horizontal:false,vertical:true)
    }
}
struct WorkspaceRow: View {
    let role:AppRole
    let title:String
    let detail:String
    let icon:String
    let status:String
    let action:()->Void
    @Environment(\.dynamicTypeSize) private var size
    var body: some View {
        Button(action:action) {
            HStack(spacing:10) {
                if !icon.isEmpty {
                    Image(systemName:icon).font(.callout).frame(width:36,height:36).foregroundStyle(role.ink)
                        .background(role.mist,in:RoundedRectangle(cornerRadius:12)).accessibilityHidden(true)
                }
                VStack(alignment:.leading,spacing:4) {
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Color.pageInk)
                    if !detail.isEmpty { Text(detail).font(.caption).foregroundStyle(Color.pageMuted) }
                    if size.isAccessibilitySize && !status.isEmpty { StatusStamp(role:role,text:status) }
                }
                Spacer(minLength:0)
                if status.isEmpty {
                    Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(Color.pageMuted)
                } else if !size.isAccessibilitySize {
                    StatusStamp(role:role,text:status)
                }
            }.multilineTextAlignment(.leading).frame(minHeight:36).paper(12,17).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}
struct MetricStrip: View {
    let role:AppRole
    let data:[(String,Int)]
    @Environment(\.dynamicTypeSize) private var size
    var body: some View {
        let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment:.leading)) : AnyLayout(HStackLayout(spacing:9))
        layout {
            ForEach(data.indices,id:\.self) { i in
                if i > 0 && !size.isAccessibilitySize { Divider().frame(height:40) }
                VStack(alignment:.leading,spacing:4) {
                    Text(String(format:"%02d",data[i].1)).font(.system(.title,design:.rounded).bold())
                    Text(data[i].0).font(.caption).foregroundStyle(Color.pageMuted)
                }.frame(maxWidth:.infinity,alignment:.leading).accessibilityElement(children:.combine)
            }
        }.paper(16,20,role.mist)
    }
}
struct FilterBar: View {
    let names:[String]
    @Binding var selection:Int
    var body: some View {
        ScrollView(.horizontal,showsIndicators:false) {
            HStack(spacing:7) {
                ForEach(names.indices,id:\.self) { n in
                    Button { selection = n } label:{
                        Text(names[n]).font(.footnote.weight(.medium)).padding(.horizontal,13).padding(.vertical,10)
                            .foregroundStyle(selection == n ? Color.white : Color.pageInk)
                            .background(selection == n ? Color.pine : Color.pageCard,in:RoundedRectangle(cornerRadius:15))
                            .frame(minHeight:44)
                    }.buttonStyle(.plain).accessibilityAddTraits(selection == n ? .isSelected : [])
                }
            }
        }
    }
}
struct DeskSearch: View {
    let hint:String
    @Binding var value:String
    var body: some View {
        HStack {
            Image(systemName:"magnifyingglass").foregroundStyle(Color.pageMuted)
            TextField(hint,text:$value).submitLabel(.search)
            if !value.isEmpty {
                Button { value = "" } label: { Image(systemName:"xmark.circle.fill").frame(width:44,height:44) }.accessibilityLabel("清空搜索")
            }
        }.font(.subheadline).padding(.horizontal,12).frame(minHeight:44).background(Color.pageCard,in:RoundedRectangle(cornerRadius:16))
    }
}
struct IdentityPanel: View {
    let role:AppRole
    let name:String
    let info:String
    var body: some View {
        HStack(spacing:13) {
            Text(role.mark).font(.title.bold()).foregroundStyle(role.ink).frame(width:55,height:55).background(Color.pageCard,in:RoundedRectangle(cornerRadius:18))
            VStack(alignment:.leading,spacing:6) {
                Text(name).font(.headline)
                Text(info).font(.caption).foregroundStyle(Color.pageMuted)
            }
        }.multilineTextAlignment(.leading).paper(18,23,role.mist)
    }
}
struct ProgressTile: View {
    let role:AppRole
    let name:String
    let note:String
    let status:String
    let done:Int
    let total:Int
    let action:()->Void
    var body: some View {
        Button(action:action) {
            VStack(alignment:.leading,spacing:10) {
                HStack {
                    Text(name).font(.headline)
                    Spacer()
                    StatusStamp(role:role,text:status)
                }
                Text(note).font(.footnote).foregroundStyle(Color.pageMuted)
                ProgressView(value:Double(done),total:Double(max(total,1))).tint(role.accent)
                HStack {
                    Text("已验收 \(done) / \(total) 期")
                    Spacer()
                    Text("查看详情  ›")
                }.font(.caption).foregroundStyle(Color.pageMuted)
            }.multilineTextAlignment(.leading).paper(15,21)
        }.buttonStyle(.plain)
    }
}
