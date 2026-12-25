#if Command
    import File_System
    import Process
    import Product_Macro
    import Rule
    import Rule_Composition
    import Rule_Fork
    import Rule_Sweep

    extension Rule.Application.Fork.Oracle {
        @Memberwise
        struct Tested: Sendable {
            let status: Process.Status
            let text: Swift.String
            let listing: Rule::Rule.Fork.Oracle.Listing
            let shared: [Swift.String]
            var apart: Rule::Rule.Fork.Oracle.Apart
        }
    }

    extension Rule.Application.Fork.Oracle.Tested {
        var reports: [Swift.String] { shared + apart.reports }

        var failures: [Rule::Rule.Sweep.XUnit.Failure] {
            Rule::Rule.Sweep.XUnit.failures(in: reports) + apart.ended
        }

        var gaps: [Rule::Rule.Fork.Oracle.Gap] {
            guard case .exited = status else { return [] }
            return apart.gaps(trap: Self.trap(in: text, status))
        }

        init(in directory: File.Directory, report: Swift.String, logs: Swift.String) async throws(Rule::Rule.Error) {
            let tool = Rule.Application.Compose()
            let listed = try await tool.swift(["test", "list", "--skip-build"], in: directory, log: "\(logs)test-list.log", timeout: .seconds(600))
            guard case .exited(code: 0) = listed.status else {
                throw .process("swift test list ended \(listed.status); see \(logs)test-list.log")
            }
            let listing = Rule::Rule.Fork.Oracle.Listing(output: listed.text)
            let run = try await tool.swift(
                ["test", "--skip-build", "--parallel", "--xunit-output", report],
                in: directory,
                log: "\(logs)test.log",
                timeout: .seconds(3600)
            )
            let shared = Self.reports(at: report)
            self.init(status: run.status, text: run.text, listing: listing, shared: shared, apart: .init(missing: listing.missing(in: shared)))
            guard case .exited = run.status else { return }
            var number = 0
            while let part = apart.next {
                number += 1
                print("\(part.tests.count) tests without a result run apart")
                let report = "\(logs)apart-\(number).xml"
                let run = try await tool.swift(
                    ["test", "--skip-build", "--parallel", "--xunit-output", report] + part.filters,
                    in: directory,
                    log: "\(logs)apart-\(number).log",
                    timeout: .seconds(600)
                )
                var trap: Swift.String? = Self.trap(in: run.text, run.status)
                if case .exited(code: 0) = run.status { trap = nil }
                apart.take(reports: Self.reports(at: report), trap: trap)
            }
        }

        static func trap(in text: Swift.String, _ status: Process.Status) -> Swift.String {
            Rule::Rule.Sweep.Reason(log: text).trap ?? "swift test ended \(status)"
        }

        static func reports(at report: Swift.String) -> [Swift.String] {
            var reports: [Swift.String] = []
            for file in [report, report.replacing(".xml", with: "-swift-testing.xml")] {
                do { reports.append(try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path(file))) } catch {}
            }
            return reports
        }
    }
#endif
