#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `static condition`: Self {
            Self(
                "static condition",
                statement: "A condition with a parameter is a method on the query, not a static function.",
                reason: "A static function does not chain, so the next question writes it again.",
                basis: .judgement(nil),
                fix: "`extension SQL.Where where From == Record { func of(_ owner: Int) -> Self { self.where { "
                    + "$0.owner.eq(owner) } } }`, called as `Record.all.of(owner)`.",
                applies: .not(.tests),
                check: .detector(
                    sees: "a static function that takes a parameter and returns a `SQL.Where` of the type it stands in",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "with a parameter",
                        at: "Sources/Controls SQL/Item.swift",
                        """
                        extension Item {
                          static func of(_ owner: Int) -> SQL.Where<Self> { Self.where { $0.owner.eq(owner) } }
                        }
                        """
                    ),
                    .passes(
                        "as an extension on the query",
                        at: "Sources/Controls SQL/Item.swift",
                        """
                        extension SQL.Where where From == Item {
                          func of(_ owner: Int) -> Self { self.where { $0.owner.eq(owner) } }
                        }
                        """
                    ),
                    .passes(
                        "that is a finished statement",
                        at: "Sources/Controls SQL/Item.swift",
                        """
                        extension Item {
                          static func cancel(_ id: Int) -> some SQL.Statement<()> { Self.where { $0.id.eq(id) }.delete() }
                        }
                        """
                    ),
                    .outside(
                        "in a test file",
                        at: "Tests/Controls SQL Tests/Item Tests.swift",
                        """
                        extension Item {
                          static func of(_ owner: Int) -> SQL.Where<Self> { Self.where { $0.owner.eq(owner) } }
                        }
                        """
                    ),
                    .missed(
                        "as a free function",
                        at: "Sources/Controls SQL/Item.swift",
                        why: "only static functions are read",
                        """
                        func items(of owner: Int) -> SQL.Where<Item> { Item.where { $0.owner.eq(owner) } }
                        """
                    ),
                ]
            )
        }
    }
#endif
