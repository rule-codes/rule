#if Command
    package import Rule

    extension Rule.Source {
        package struct Repaired: Sendable, Equatable {
            package let rewritten: [Swift.String]
            package let added: [Swift.String]
            package let deleted: [Swift.String]
            package let moved: [Moved]
            package let declined: [Declined]
            package let repairs: [Repair]

            package init(
                rewritten: [Swift.String],
                added: [Swift.String] = [],
                deleted: [Swift.String] = [],
                moved: [Moved] = [],
                declined: [Declined],
                repairs: [Repair] = []
            ) {
                self.rewritten = rewritten.sorted()
                self.added = added.sorted()
                self.deleted = deleted.sorted()
                self.moved = moved.sorted { ($0.from, $0.to) < ($1.from, $1.to) }
                self.declined = declined.sorted { ($0.file, $0.reason) < ($1.file, $1.reason) }
                self.repairs = repairs
            }
        }
    }

    extension Rule.Source.Repaired {
        package var changed: Swift.Bool {
            !(rewritten.isEmpty && added.isEmpty && deleted.isEmpty && moved.isEmpty)
        }
    }
#endif
