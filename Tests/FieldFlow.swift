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
    static func act(_ m: inout FieldBook, _ i:Int, _ role:AppRole, _ action:WorkspaceAction) {
        let snapshot = m.workspace(role)[i]
        let result = m.handle(action,role:role,phase:snapshot,text:"reply")
        precondition(result == nil)
        precondition(m.handle(action,role:role,phase:snapshot,text:"again") != nil)
    }
    static func main() throws {
        precondition(DeskPage.allCases.count == 55)
        precondition(!DeskPage.scoped.contains(.money) && !DeskPage.scoped.contains(.editor))
        var m = FieldBook()
        precondition(m.total == 9000 && m.bills.count == 3)
        m.replaceOffer()
        precondition(!m.respond(3))
        precondition(m.respond(4,reason:"other"))
        precondition(!m.respond(4))
        m.replaceOffer()
        precondition(m.respond(5))
        act(&m,3,.enterprise,.agree)
        precondition(!m.stages[3].start(0))
        m.simulateRegistration(3)
        precondition(m.total == 12000 && m.bills.count == 6)
        for i in [3,4] {
            run(&m,i,i-2)
            act(&m,i,.internalTeam,.approve)
            act(&m,i,.internalTeam,.publish)
            precondition(m.workspace(.enterprise)[i].copies.count == 1)
            m.simulateRegistration(i)
            precondition(m.stages[i].state == .forward)
            act(&m,i,.enterprise,.accept)
            m.simulateRegistration(i)
        }
        precondition(m.total == 27000)
        run(&m,1,0)
        act(&m,1,.internalTeam,.reject)
        precondition(m.stages[1].docs.count == 3)
        run(&m,1,0)
        act(&m,1,.internalTeam,.approve)
        act(&m,1,.internalTeam,.publish)
        act(&m,1,.enterprise,.change)
        precondition(!m.stages[1].state.active)
        act(&m,1,.internalTeam,.relay)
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
        var linked = FieldBook()
        let initial = linked.workspace(.enterprise)[1]
        precondition(initial.records.isEmpty && initial.copies.isEmpty && initial.actions.isEmpty)
        linked.stages[1].draft = FieldDocument(body:"internal source",file:"private.pdf")
        let token = linked.stages[1].revision
        precondition(linked.submitStage(1,token:token) == nil)
        precondition(linked.submitStage(1,token:token) != nil)
        let pending = linked.workspace(.internalTeam)[1]
        precondition(linked.handle(.approve,role:.enterprise,phase:pending,text:"x") != nil)
        precondition(linked.handle(.reject,role:.internalTeam,phase:pending,text:" ") != nil)
        act(&linked,1,.internalTeam,.approve)
        precondition(linked.workspace(.enterprise)[1].copies.isEmpty)
        act(&linked,1,.internalTeam,.publish)
        act(&linked,1,.enterprise,.change)
        act(&linked,1,.internalTeam,.republish)
        precondition(linked.stages[1].docs.count == 3 && linked.stages[1].enterpriseCopies.count == 2)
        let saved = try JSONEncoder().encode(linked)
        var restored = try JSONDecoder().decode(FieldBook.self,from:saved)
        let enterprise = restored.workspace(.enterprise)[1]
        precondition(enterprise.records.isEmpty && enterprise.copies.count == 2)
        precondition(enterprise.copies.allSatisfy { $0.body == "reply" && !$0.detail.contains("private") })
        act(&restored,1,.enterprise,.accept)
        precondition(restored.total == 9000 && restored.stages[1].state == .accepted)
        precondition(restored.workspace(.enterprise)[1].actions.isEmpty)
        precondition(restored.workspace(.internalTeam)[1].actions.isEmpty)
        var offer = FieldBook()
        act(&offer,3,.enterprise,.agree)
        precondition(offer.respond(3) && offer.stages[3].state == .fund)
        print("Shared approvals, role isolation, independent copies, stale actions and persistence OK")
        print("55 routes, task roles, evidence, retries, service and settlement OK")
    }
}
