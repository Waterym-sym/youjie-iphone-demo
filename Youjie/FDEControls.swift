import SwiftUI

extension Color {
    static func fde(_ value: Int, night: Int? = nil) -> Color {
        Color(uiColor: UIColor { traits in
            let n = traits.userInterfaceStyle == .dark ? (night ?? value) : value
            return UIColor(red: CGFloat(n >> 16)/255, green: CGFloat((n >> 8)&255)/255,
                           blue: CGFloat(n&255)/255, alpha: 1)
        })
    }
    static let fdeAccent = fde(0x245bec,night:0x85b2ff)
    static let fdeText = fde(0x101e37,night:0xf1f6ff)
    static let fdeMuted = fde(0x5c6a80,night:0xb5c2d8)
    static let fdeCard = fde(0xffffff,night:0x1b283f)
    static let fdeBase = fde(0xf6f8fc,night:0x0d1729)
}
struct FDEGlass: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) var solid
    @ViewBuilder func body(content: Content) -> some View {
        if solid {
            content.background(Color.fdeCard,in:Capsule())
        } else if #available(iOS 26, *) {
            content.glassEffect(.regular.tint(Color.fdeCard.opacity(0.46)).interactive(), in: Capsule())
        } else {
            content.background(.thinMaterial,in:Capsule())
                .background(Color.fdeCard.opacity(0.55),in:Capsule())
                .overlay(Capsule().stroke(.white.opacity(0.5),lineWidth:1))
        }
    }
}
struct FDEPrimary: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) var reduced
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.body.weight(.semibold)).foregroundStyle(.white)
            .padding(.horizontal,12).padding(.vertical,10)
            .frame(maxWidth:.infinity,minHeight:49)
            .background(LinearGradient(colors:[Color.fde(0x3678ff),Color.fde(0x124be3)], startPoint:.topLeading,endPoint:.bottomTrailing),in:Capsule())
            .overlay(Capsule().strokeBorder(.white.opacity(0.35)))
            .shadow(color:.blue.opacity(0.19),radius:6,y:4)
            .contentShape(Capsule()).opacity(enabled ? 1 : 0.45)
            .scaleEffect(configuration.isPressed && !reduced ? 0.97 : 1)
    }
}
extension View {
    func fdePanel() -> some View {
        self.background(Color.fdeCard,in:RoundedRectangle(cornerRadius:23,style:.continuous))
            .shadow(color:.black.opacity(0.045),radius:7,y:3)
    }
}
struct FDETicket: Shape {
    func path(in r: CGRect) -> Path {
        var path = Path(roundedRect:r,cornerRadius:25)
        for x in [r.minX,r.maxX] {
            path.addEllipse(in:CGRect(x:x-11,y:181,width:22,height:22))
        }
        return path
    }
}
struct FDEHold: View {
    let submit: () -> Void
    let alternative: () -> Void
    @State private var pressed = false
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        Text("长按 1.2 秒提交").font(.headline).foregroundStyle(.white)
            .frame(maxWidth:.infinity,minHeight:50)
            .background(alignment:.leading) {
                Color.fde(0x1239ac).scaleEffect(x:pressed ? 1 : 0,y:1,anchor:.leading)
                    .animation(pressed && !reduced ? .linear(duration:1.2) : nil,value:pressed)
            }
            .background(Color.fde(0x2665ed)).clipShape(Capsule()).contentShape(Capsule())
            .onLongPressGesture(minimumDuration:1.2,maximumDistance:20,perform:submit,onPressingChanged:{ pressed = $0 })
            .accessibilityAddTraits(.isButton).accessibilityAction { alternative() }
    }
}
extension FDEHome {
    func tool(_ icon:String,_ title:String,dot:Bool = false,_ action:@escaping () -> Void) -> some View {
        Button(action:action) {
            Image(systemName:icon).font(.system(size:19,weight:.medium))
                .frame(width:44,height:44).overlay(alignment:.topTrailing) {
                    if dot { Circle().fill(.orange).frame(width:8,height:8).padding(9) }
                }.contentShape(Circle())
        }.accessibilityLabel(title).modifier(FDEGlass())
    }
    func heading(_ title:String) -> some View {
        Text(title).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
    }
    func groupTitle(_ title:String) -> some View {
        Text(title).font(.title3.bold()).accessibilityAddTraits(.isHeader)
    }
    func row(_ target: FDESheet,_ icon:String,_ title:String,_ sub:String,_ tint:Color = .fdeAccent, message:Bool = false) -> some View {
        Button { state.open(target) } label: {
            HStack(spacing:12) {
                Image(systemName:icon).font(.system(size:21,weight:.medium))
                    .frame(width:44,height:44).foregroundStyle(tint)
                    .background(tint.opacity(0.11),in:RoundedRectangle(cornerRadius:15))
                VStack(alignment:.leading,spacing:5) {
                    Text(title).font(.body.weight(.semibold))
                    Text(sub).font(.footnote).foregroundStyle(Color.fdeMuted)
                }.multilineTextAlignment(.leading).frame(maxWidth:.infinity,alignment:.leading)
                if message && state.unread.contains(target) {
                    Circle().fill(Color.fdeAccent).frame(width:8,height:8).accessibilityLabel("未读")
                } else {
                    Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(Color.fdeMuted)
                }
            }.padding(.horizontal,16).padding(.vertical,12).frame(minHeight:74).contentShape(Rectangle())
        }
    }
    func file(_ target:FDESheet,_ subtitle:String) -> some View {
        Button { state.open(target) } label: {
            HStack(spacing:12) {
                Text("PDF").font(.system(size:11,weight:.bold)).foregroundStyle(.white)
                    .frame(width:32,height:38).background(Color.fde(0xf84b38),in:RoundedRectangle(cornerRadius:6))
                VStack(alignment:.leading,spacing:4) {
                    Text("报表验证记录.pdf").font(.subheadline.bold())
                    Text(subtitle).font(.caption).foregroundStyle(Color.fdeMuted)
                }.frame(maxWidth:.infinity,alignment:.leading)
                Image(systemName:"chevron.right").font(.footnote).foregroundStyle(Color.fdeMuted)
            }.padding(12).background(Color.fdeBase,in:RoundedRectangle(cornerRadius:14))
        }
    }
    func field(_ label:String,_ value:String) -> some View {
        HStack(alignment:.firstTextBaseline) {
            Text(label).foregroundStyle(Color.fdeMuted)
            Spacer()
            Text(value).fontWeight(.semibold).multilineTextAlignment(.trailing)
        }.font(.subheadline).frame(minHeight:37)
    }
    func empty(_ title:String,_ note:String) -> some View {
        VStack(spacing:10) {
            Image(systemName:"checkmark.circle.fill").font(.title).foregroundStyle(.teal)
            Text(title).font(.headline)
            Text(note).font(.footnote).foregroundStyle(Color.fdeMuted)
        }.frame(maxWidth:.infinity).padding(.vertical,26).padding(.horizontal)
    }
    func filterButton(_ text:String,_ value:Bool,_ choice:Binding<Bool>) -> some View {
        Button { choice.wrappedValue = value } label: {
            Text(text).font(.body.weight(choice.wrappedValue == value ? .bold : .medium))
                .foregroundColor(choice.wrappedValue == value ? .fdeText : .fdeMuted)
                .frame(minHeight:44).overlay(alignment:.bottom) {
                    if choice.wrappedValue == value { Capsule().frame(width:23,height:4) }
                }
        }.accessibilityAddTraits(choice.wrappedValue == value ? .isSelected : [])
    }
}
