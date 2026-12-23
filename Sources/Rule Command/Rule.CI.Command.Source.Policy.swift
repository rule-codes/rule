#if Command
    package import Rule
    package import Source_Report

    extension Rule.CI.Command.Source {
        package enum Policy: Swift.String, Sendable, CaseIterable {
            case advisory
            case strict
        }
    }

    extension Rule.CI.Command.Source.Policy {

        package func code(
            status: Rule::Rule.Source.Report.Status,
            errors: Swift.Bool
        ) -> Swift.Int32 {
            switch (status, self) {
            case (.unmeasured, _): status.code
            case (_, .advisory): Rule::Rule.Source.Report.Status.clean.code
            case (_, .strict): errors ? Rule::Rule.Source.Report.Status.findings.code : Rule::Rule.Source.Report.Status.clean.code
            }
        }
    }
#endif
