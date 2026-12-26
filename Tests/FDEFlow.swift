@main
struct FDEFlow {
    static func main() {
        var state = FDEModel()
        state.submit()
        state.open(.delivery)
        state.open(.draft)
        state.submit()
        precondition(state.version == 2 && !state.unread.contains(.delivery))
        state.open(.verify)
        state.submit()
        state.open(.delivery)
        precondition(state.version == 3 && state.sheet == .versions)
        state.open(.terms)
        state.open(.decline)
        state.reason = " "
        state.respond(.explained)
        precondition(state.pending)
        state.reason = "档期冲突"
        state.respond(.explained)
        state.respond(.agreed)
        precondition(state.decision == .explained && state.responded)
        state = FDEModel()
        state.open(.terms)
        state.respond(.agreed)
        state.markAll()
        state.masked = true
        precondition(state.decision == .agreed && state.unread.isEmpty && !state.sent)
        precondition(!state.received.contains("9") && !state.fee.contains("18"))
        print("FDE flow passed")
    }
}
