import Testing
@testable import TallyKit

@Suite("ProjectRef")
struct ProjectRefTests {
    @Test("ProjectRef equality requires all fields match")
    func equalityChecksAllFields() {
        let a = ProjectRef(sinkID: "harvest", externalProjectID: "12345", displayName: "Acme")
        let b = ProjectRef(sinkID: "harvest", externalProjectID: "12345", displayName: "Acme")
        let c = ProjectRef(sinkID: "harvest", externalProjectID: "99999", displayName: "Acme")
        #expect(a == b)
        #expect(a != c)
    }
}
