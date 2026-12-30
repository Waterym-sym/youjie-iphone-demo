import Foundation

@main struct WorkbenchRead {
    static func main() async throws {
        let op = WorkbenchAPI(), fde = WorkbenchAPI(), company = WorkbenchAPI()
        defer { op.close(); fde.close(); company.close() }
        for api in [op,fde,company] { precondition(api.base.host == "127.0.0.1") }
        do { _ = try await op.context(id:3); fatalError() } catch WBFailure.expired {}
        do { _ = try await op.login(email:"preview@example.invalid",password:"wrong"); fatalError() } catch WBFailure.login {}
        let staff = try await op.login(email:"preview@example.invalid",password:"fixture")
        let advisor = try await fde.login(email:"fde@example.invalid",password:"fixture")
        let owner = try await company.login(email:"enterprise@example.invalid",password:"fixture")
        precondition(staff.staff && !advisor.staff && advisor.hasFdeProfile && !owner.staff)
        do { _ = try await fde.context(id:3); fatalError() } catch WBFailure.expired {}
        let today = try await op.overview(manage:true,page:1)
        let page = try await op.list(view:"projects",manage:true,page:2,search:"分页")
        let unread = try await op.list(view:"messages",manage:false,page:1,filter:"unread")
        let assigned = try await fde.list(view:"projects",manage:false,page:1,filter:"assignments")
        precondition(page.docs.first?.id == 21 && page.totalDocs == 21 && page.totalPages == 2)
        precondition(unread.totalDocs == 1 && assigned.docs.isEmpty)
        let place = try await op.target(unread.docs[0].id)
        precondition(place.manage && place.id == today.docs[0].id)
        do { _ = try await fde.detail(place); fatalError() } catch WBFailure.forbidden {}
        do { _ = try await op.target(43); fatalError() } catch WBFailure.unavailable {}
        let personal = WBLocation(kind:"projects",id:7,manage:false)
        do { _ = try await op.detail(personal); fatalError() } catch WBFailure.forbidden {}
        let all = try await op.detail(place)
        let work = try await fde.detail(personal)
        let client = try await company.detail(personal)
        precondition(all.flow?.acceptance == "已验收 1 / 2 期" && client.flow?.acceptance == all.flow?.acceptance)
        precondition(work.flow?.viewer == "fde" && work.flow?.acceptance == nil)
        precondition(client.flow!.phases.flatMap(\.nodes).flatMap(\.files).isEmpty)
        let node = work.flow!.phases[1].nodes.first { $0.nodeKey == today.docs[0].nodeKey }!
        let file = node.versions![0].files[0]
        precondition(file.id == 91 && node.round == 1)
        let (image,type) = try await fde.attachment(file)
        precondition(!image.isEmpty && type == "image/png")
        do { _ = try await company.attachment(file); fatalError() } catch WBFailure.forbidden {}
        for bad in ["https://example.invalid"+file.href, file.href+"&node=9",file.href+"&other=1","/api/workspace/v2/file?node=9&file=2"] {
            do { _ = try WorkbenchAPI.fileParameters(WBFile(name:"other",href:bad,id:91)); fatalError() }
            catch WBFailure.file {}
        }
        await op.logout()
        let stillSignedIn = try await fde.context(id:2)
        precondition(stillSignedIn == advisor)
        print("Workbench OK: isolated sessions, visibility, pagination, routing, rounds and protected files")
    }
}
