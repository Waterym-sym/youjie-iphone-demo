import Foundation

@main
struct Flow {
    static func main() {
        var job = Job.examples()[0]
        func act(_ actor: Actor, reject: Bool = false, file: Attachment? = nil) -> Bool {
            job.apply(actor, reject: reject, text:"模拟核验", candidate:.fde, amount:10000, file:file)
        }
        let bytes = Data("示例".utf8)
        func upload(_ id: Int) -> Attachment { Attachment(id:id, name:"sample.txt", bytes:bytes, note:"交接") }
        precondition(!act(.member))
        precondition(!act(.fde))
        precondition(act(.fde,file:upload(1)))
        precondition(job.files[0].verified && job.attachments(.admin).isEmpty)
        precondition(act(.pm,reject:true) && job.files.count == 1)
        precondition(act(.fde,file:upload(2)))
        precondition(act(.pm) && job.attachments(.admin).count == 1)
        precondition(act(.member) && job.stage == .accept && !act(.member))
        precondition(act(.admin) && job.stage == .bill)
        precondition(act(.admin) && act(.finance) && act(.finance) && act(.fde))
        precondition(job.stage == .done)
        print("Passed handoff, rework, access, acceptance and settlement")
    }
}
