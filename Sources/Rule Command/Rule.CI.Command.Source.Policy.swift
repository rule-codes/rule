public import Rule_CI_Model
public import Rule_Model
public import Source_Report

extension Rule.CI.Command.Source {
    public enum Policy: Swift.String, Sendable, CaseIterable {
        case advisory
        case strict
    }
}

extension Rule.CI.Command.Source.Policy {

    public func code(
        status: Rule_Model::Rule.Source.Report.Status,
        errors: Swift.Bool
    ) -> Swift.Int32 {
        switch (status, self) {
        case (.unmeasured, _): status.code
        case (_, .advisory): Rule_Model::Rule.Source.Report.Status.clean.code
        case (_, .strict): errors ? Rule_Model::Rule.Source.Report.Status.findings.code : Rule_Model::Rule.Source.Report.Status.clean.code
        }
    }
}
