#if Command
    extension Rule.Source.Repair.Plan {
        package struct Coder: JSON.Coding {
            package let object = JSON.Object(
                JSON.Member("schema", JSON.Number<Swift.Int>()),
                JSON.Member("subject", Rule::Rule.Source.Subject.Binding.coder),
                JSON.Member("profile", Rule::Rule.Source.Profile.Digest.coder),
                JSON.Member("sources", Rule::Rule.Source.Files.Digest.coder),
                JSON.Member("operations", JSON.Array(Rule::Rule.Source.Repair.Operation.coder)),
                JSON.Member("refusals", JSON.Array(Rule::Rule.Source.Repair.Refusal.coder)),
                JSON.Member("postconditions", JSON.Array(Rule::Rule.Source.Repair.Postcondition.coder))
            )

            package init() {}
        }
    }

    extension Rule.Source.Repair.Plan.Coder {
        package var shape: JSON.Shape { object.shape }

        package func parse(_ input: inout JSON.Span.Stream) throws(JSON.Error) -> Rule::Rule.Source.Repair.Plan {
            let (schema, subject, profile, sources, operations, refusals, postconditions) = try object.parse(&input)
            guard schema == Rule::Rule.Source.Repair.Plan.schema else {
                throw .typeMismatch(expected: "source repair schema 3", got: "other schema")
            }
            return Rule::Rule.Source.Repair.Plan(
                subject: subject,
                profile: profile,
                sources: sources,
                operations: operations,
                refusals: refusals,
                postconditions: postconditions
            )
        }

        package func serialize(
            _ output: borrowing Rule::Rule.Source.Repair.Plan,
            into buffer: inout [Swift.UInt8]
        ) throws(JSON.Error) {
            let plan = copy output
            try object.serialize(
                (
                    Rule::Rule.Source.Repair.Plan.schema,
                    plan.subject,
                    plan.profile,
                    plan.sources,
                    plan.operations,
                    plan.refusals,
                    plan.postconditions
                ),
                into: &buffer
            )
        }
    }
#endif
