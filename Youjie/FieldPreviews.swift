#if DEBUG && targetEnvironment(simulator)
import SwiftUI

// Run only on the CI simulator. Each destination gets independent sample data.
@MainActor enum FieldPreviews {
    static func example(_ page:DeskPage) -> (FieldBook,DeskRoute) {
        var book = FieldBook()
        var route = DeskRoute(page:page)
        if [.terms,.agree,.decline,.response,.assign,.access].contains(page) { route.index = 3 }
        if [.ticket,.repair,.tickets,.bill,.dispute].contains(page) { route.index = 0 }
        if [.bill,.dispute,.note,.fix].contains(page) { route.item = 0 }
        if page == .event { route.item = 2 }
        if page == .version { route.item = 1 }
        if page == .response { _ = book.respond(3) }
        if page == .visit || page == .diagnose { book.visitLog = ["复核出入库单，盘点差异集中在换班时段。"] }
        if page == .assign { book.stages[3].state = .ready }
        if page == .tickets || page == .repair { book.ticket = 1 }
        if page == .risks { book.issues = [DeskIssue(stage:1,body:"数据 · 需要补充空值样本")] }
        if page == .archive {
            book.stages[1].state = .paid
            book.stages[2].state = .paid
        }
        if page == .release {
            route.index = 2
            book.stages[1].state = .paid
            book.stages[2].state = .ready
            book.stages[2].step = .doing
        }
        if [.qa,.survey,.journal,.fix,.bench].contains(page) {
            book.stages[1].step = .doing
            book.stages[1].qa = page == .fix ? [-1,1,1] : [1,-1,1]
        }
        if [.editor,.check,.result].contains(page) {
            var p = book.stages[1]
            p.step = .done
            p.qa = [1,1,1]
            p.survey = "已核对样本"
            p.journals = ["完成复测"]
            p.draft = FieldDocument(body:"已补充异常样例与人工复核结果。",file:"报表验证记录.pdf")
            if page == .result {
                let token = p.revision
                _ = p.send(token,offline:false)
                route.item = 2
            }
            book.stages[1] = p
        }
        book.reduce = true
        return (book,route)
    }

    static func capture(_ s:DeskSession) async {
        guard ProcessInfo.processInfo.arguments.contains("-fieldGallery") else { return }
        let dir = FileManager.default.urls(for:.documentDirectory,in:.userDomainMask)[0]
        do {
            try await Task.sleep(nanoseconds:2_000_000_000)
            var slot = 0
            for (n,page) in DeskPage.allCases.enumerated() {
                let (book,route) = example(page)
                if let t = DeskPage.roots.firstIndex(of:page) { slot = t; s.tab = t }
                s.book = book
                s.paths[slot] = DeskPage.roots.contains(page) ? [] : [route]
                try await Task.sleep(nanoseconds:1_400_000_000)
                let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap { $0.windows }
                guard let window = windows.first(where:{ $0.isKeyWindow }) else { return }
                let format = UIGraphicsImageRendererFormat()
                format.scale = 2
                let renderer = UIGraphicsImageRenderer(bounds:window.bounds,format:format)
                let data = renderer.pngData { _ in window.drawHierarchy(in:window.bounds,afterScreenUpdates:true) }
                let name = String(format:"%02d",n+1) + "-\(page).png"
                try data.write(to:dir.appendingPathComponent(name),options:.atomic)
            }
        } catch { print("Gallery stopped: \(error)") }
    }
}
#endif
