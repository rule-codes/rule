#if Command
    import Rule

    extension Rule.Application.Context {
        package struct Listing: Sendable, Equatable {
            package let text: Swift.String
            package let rules: Swift.Int

            package init(text: Swift.String, rules: Swift.Int = 0) {
                self.text = text
                self.rules = rules
            }
        }
    }

    extension Rule.Application.Context.Listing {
        init(listed: Swift.String, notes: [Swift.String]) {
            let intro = "One line per rule: id (severity): statement. `rule codes lint --rules --kind <kind>` shows what each rule sees and an example."
            self.init(
                text: ([intro] + notes + ["", listed]).joined(separator: "\n"),
                rules: listed.split(separator: "\n").dropFirst().count { !$0.hasPrefix("== ") }
            )
        }
    }
#endif
