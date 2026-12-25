#if Command
    import File_System
    import Process
    import Product_Macro
    import Rule
    import Rule_Composition

    extension Rule.Application.Fork.Oracle {
        @Memberwise
        struct Whole: Sendable {
            let status: Process.Status
            let text: Swift.String
            let reports: [Swift.String]
        }
    }

    extension Rule.Application.Fork.Oracle.Whole {
        var spread: Swift.Set<Swift.String> { Rule::Rule.Composition.Log.unmeasured(in: text) }

        init(
            in directory: File.Directory,
            report: Swift.String,
            log: Swift.String,
            filters: [Swift.String] = [],
            timeout: Swift.Duration = .seconds(3600)
        ) async throws(Rule::Rule.Error) {
            let run = try await Rule.Application.Compose().swift(
                ["test", "--skip-build", "--parallel", "--xunit-output", report] + filters,
                in: directory,
                log: log,
                timeout: timeout
            )
            self.init(status: run.status, text: run.text, reports: Self.reports(at: report))
        }

        static func reports(at report: Swift.String) -> [Swift.String] {
            [report, report.replacing(".xml", with: "-swift-testing.xml")].compactMap(Rule.Application.Fork.Surface.text)
        }
    }
#endif
