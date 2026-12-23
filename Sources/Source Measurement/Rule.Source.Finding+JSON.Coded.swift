#if Command
    internal import Path

    extension Rule.Source.Finding: JSON.Coded {
        package struct Coder: JSON.Coding {
            package let object = JSON.Object(
                JSON.Member("rule", Rule::Rule.Source.Check.ID.coder),
                JSON.Member("fileID", JSON.String()),
                JSON.Member("filePath", JSON.Optional(JSON.String())),
                JSON.Member("line", JSON.String()),
                JSON.Member("column", JSON.String()),
                JSON.Member("severity", JSON.String()),
                JSON.Member("identifier", JSON.String()),
                JSON.Member("message", JSON.String()),
                JSON.Member("repair", Rule::Rule.Source.Repair.Capability.coder)
            )

            package init() {}
        }

        package static var coder: Coder { Coder() }
    }

    extension Rule.Source.Finding.Coder {
        package var shape: JSON.Shape { object.shape }

        package func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule::Rule.Source.Finding {
            let (rule, fileID, file, line, column, severity, identifier, message, repair) =
                try object.parse(&input)
            let level: Diagnostic.Severity
            switch severity {
            case "error": level = .error
            case "warning": level = .warning
            case "note": level = .note
            case "remark": level = .remark
            default: throw .typeMismatch(expected: "diagnostic severity", got: severity)
            }
            guard let line = Swift.Int(line), let column = Swift.Int(column) else {
                throw .typeMismatch(expected: "source location", got: "invalid")
            }
            let filePath: Path?
            do throws(Path.Error) {
                filePath = try file.map { text throws(Path.Error) in try Path(validating: text) }
            } catch {
                throw .typeMismatch(expected: "file path", got: error.description)
            }
            return Rule::Rule.Source.Finding(
                rule: rule,
                diagnostic: .init(
                    location: .init(
                        fileID: fileID,
                        filePath: filePath,
                        line: Text.Line.Number(UInt(line)),
                        column: Text.Line.Column(_unchecked: Cardinal(UInt(column)))
                    ),
                    severity: level,
                    identifier: identifier,
                    message: message
                ),
                repair: repair
            )
        }

        package func serialize(
            _ output: borrowing Rule::Rule.Source.Finding,
            into buffer: inout [Swift.UInt8]
        ) throws(JSON.Error) {
            let finding = copy output
            let severity: Swift.String
            switch finding.diagnostic.severity {
            case .error: severity = "error"
            case .warning: severity = "warning"
            case .note: severity = "note"
            case .remark: severity = "remark"
            }
            let location = finding.diagnostic.location
            try object.serialize(
                (
                    finding.rule,
                    location.file.id,
                    location.file.path?.string,
                    location.line.description,
                    location.column.description,
                    severity,
                    finding.diagnostic.identifier,
                    finding.diagnostic.message,
                    finding.repair
                ),
                into: &buffer
            )
        }
    }
#endif
