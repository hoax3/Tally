import Testing
import ExportSinks

@Suite("HarvestMappingEngine")
struct HarvestMappingEngineTests {
    @Test("rule match beats default")
    func ruleMatch() {
        let rules = [
            HarvestMappingRule(
                frontApp: "Xcode",
                projectID: "10",
                taskID: "20",
                projectName: "Acme",
                taskName: "Dev"
            ),
        ]
        let result = HarvestMappingEngine.resolve(
            dominantFrontApp: "Xcode",
            rules: rules,
            defaultProjectID: "1",
            defaultTaskID: "2"
        )
        #expect(result?.projectID == 10)
        #expect(result?.taskID == 20)
        #expect(result?.matchedRule == true)
    }

    @Test("falls back to default when no rule matches")
    func defaultFallback() {
        let result = HarvestMappingEngine.resolve(
            dominantFrontApp: "Safari",
            rules: [HarvestMappingRule(frontApp: "Xcode", projectID: "10", taskID: "20")],
            defaultProjectID: "5",
            defaultTaskID: "6",
            defaultProjectName: "Internal",
            defaultTaskName: "Admin"
        )
        #expect(result?.projectID == 5)
        #expect(result?.taskID == 6)
        #expect(result?.matchedRule == false)
        #expect(result?.projectName == "Internal")
    }

    @Test("nil when defaults invalid")
    func invalidDefaults() {
        #expect(
            HarvestMappingEngine.resolve(
                dominantFrontApp: nil,
                rules: [],
                defaultProjectID: "",
                defaultTaskID: ""
            ) == nil
        )
    }
}
