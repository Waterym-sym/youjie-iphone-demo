import Foundation

@main struct FieldFlow {
    static func run(_ book:inout FieldBook,_ i:Int,_ who:Int) {
        var p = book.stages[i]
        if p.step == .open {
            p.owner = who
            if who != 0 { precondition(!p.start(0)) }
            precondition(p.start(who))
            precondition(!p.request(who))
            p.survey = "flow"
            p.journals.append("record")
            p.test(0,passed:true)
            p.test(1,passed:false)
            p.test(2,passed:true)
        }
        p.test(1,passed:true)
        precondition(p.qa[1] == -1)
        p.test(1,passed:false,proof:"again")
        p.test(1,passed:true,proof:"fixed")
        if p.last {
            precondition(!p.request(who))
            p.training = "handover"
        }
        precondition(p.request(who))
        p.verify(byTeam:who == 0,pass:true)
        precondition(p.step == .review)
        p.verify(byTeam:who != 0,pass:true)
        precondition(p.step == .done)
        let token = p.revision, old = p.docs.count
        p.draft = FieldDocument(body:"sample",link:"http://example.org")
        precondition(p.send(token,offline:false) != nil)
        p.draft.link = "https://example.org"
        precondition(p.send(token,offline:true) != nil && p.docs.count == old && p.draft.valid)
        precondition(p.send("stale",offline:false) != nil)
        precondition(p.send(token,offline:false) == nil)
        precondition(p.send(token,offline:false) != nil && p.docs.count == old + 1)
        book.stages[i] = p
    }
    static func main() {
        precondition(DeskPage.allCases.count == 55)
        precondition(!DeskPage.scoped.contains(.money) && !DeskPage.scoped.contains(.editor))
        var m = FieldBook()
        precondition(m.total == 9000 && m.bills.count == 3)
        m.advance(3,.pending)
        precondition(!m.respond(3))
        precondition(m.respond(4,reason:"other"))
        precondition(!m.respond(4))
        m.advance(3,.pending)
        precondition(m.respond(5))
        m.advance(3,.fund)
        precondition(!m.stages[3].start(0))
        m.advance(3,.ready)
        precondition(m.total == 12000 && m.bills.count == 6)
        for i in [3,4] {
            run(&m,i,i-2)
            m.advance(i,.passed)
            m.advance(i,.forward)
            m.advance(i,.receipt)
            m.advance(i,.paid)
            precondition(m.stages[i].state == .receipt)
            m.advance(i,.accepted)
            m.advance(i,.paid)
        }
        precondition(m.total == 27000)
        run(&m,1,0)
        m.advance(1,.returned)
        precondition(m.stages[1].docs.count == 3)
        run(&m,1,0)
        m.advance(1,.passed)
        m.advance(1,.forward)
        m.advance(1,.feedback)
        precondition(!m.stages[1].state.active)
        m.advance(1,.returned)
        precondition(m.stages[1].round == 4)
        run(&m,1,0)
        m.ticket = 1
        m.service(0,"retry",passed:false)
        precondition(m.ticket == 1)
        m.service(0,"ok",passed:true)
        m.resolveTicket(close:false)
        m.service(2,"new",passed:true)
        precondition(m.ticket == 3)
        m.resolveTicket(close:true)
        precondition(m.ticket == 4 && m.total == 27000 && m.stages[0].state == .paid)
        print("55 routes, task roles, evidence, retries, service and settlement OK")
    }
}
