#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `scan in loop`: Self {
            Self(
                "scan in loop",
                statement: "a linear search (`filter`, `first`, `last`, `contains`, `firstIndex` or `lastIndex` with a closure) "
                    + "runs over a collection declared outside the loop or the closure around it, once per pass, and does not "
                    + "decide by a two-sided comparison other than equality, such as `a.matches(b)`, which no key answers.",
                reason: "The work grows with both sizes.",
                basis: .judgement(nil),
                fix: "build a `Set` or a `Dictionary` of that collection once, before the loop, and look each one up. A "
                    + "literal, a static list, the element's own collections and the rows of a `fetch.all` are not read: "
                    + "`reduced fetch` reports those, and its fix, one query, removes the scan.",
                applies: .not(.tests),
                check: .detector(
                    sees: "a linear search with a closure inside a loop or an iterating closure, on a collection whose name is "
                        + "declared outside it; a literal, a static list, the rows of a `fetch.all` and a comparison other than "
                        + "equality (a method of one value given the other, or an ordering) are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "over rows read before the loop",
                        at: "Sources/Idiom Consumer/Depths.swift",
                        """
                        func depths(_ entries: [Entry], _ placements: [Placement]) -> [Int] {
                          var depths: [Int] = []
                          for placement in placements { depths.append(entries.first { $0.name == placement.name }?.depth ?? 0) }
                          return depths
                        }
                        """
                    ),
                    .breach(
                        "inside a filter",
                        at: "Sources/Idiom Consumer/Pages.swift",
                        """
                        struct Pages { let hidden: [String]
                          func shown(_ entries: [Entry]) -> [Entry] { entries.filter { entry in !hidden.contains { $0 == entry.name } } }
                        }
                        """
                    ),
                    .passes(
                        "over the element's own collection",
                        at: "Sources/Idiom Consumer/Tagged.swift",
                        """
                        func tagged(_ entries: [Entry]) -> [Entry] {
                          var found: [Entry] = []
                          for entry in entries where entry.tags.contains(where: { $0 == "x" }) { found.append(entry) }
                          for entry in entries { let tags = entry.tags; if tags.contains(where: { $0.isEmpty }) { found.append(entry) } }
                          return found
                        }
                        """
                    ),
                    .passes(
                        "over a small fixed collection",
                        at: "Sources/Idiom Consumer/Kinds.swift",
                        """
                        func kinds(_ names: [String]) -> [String] {
                          let known = ["linux", "macos"]
                          return names.filter { name in known.contains { $0 == name } || Kind.allCases.contains { $0.rawValue == name } || \
                        ["a", "b"].contains { $0 == name } }
                        }
                        """
                    ),
                    .passes(
                        "over a list bound to a literal at file or type scope",
                        at: "Sources/Idiom Consumer/Stratum.swift",
                        """
                        let words = ["Core", "Shared"]
                        struct Stratum {
                          static let roles = ["App", "Server"]
                          static func kept(_ names: [String]) -> [String] {
                            names.filter { name in words.contains { name.hasSuffix($0) } && !roles.contains { name.hasPrefix($0) } }
                          }
                        }
                        """
                    ),
                    .breach(
                        "over a list bound at file scope to a call",
                        at: "Sources/Idiom Consumer/Known.swift",
                        """
                        let known = load()
                        func kept(_ names: [String]) -> [String] { names.filter { name in known.contains { $0 == name } } }
                        """
                    ),
                    .passes(
                        "over rows of a fetch is left to reduced fetch",
                        at: "Sources/Idiom Consumer/Names.swift",
                        """
                        func names(_ db: borrowing SQLite.Connection, _ places: [Placement]) throws -> [String] {
                          let rows = try Entry.fetch.all(db, maximum: 500)
                          return places.map { place in rows.first { $0.name == place.name }?.title ?? "" }
                        }
                        """
                    ),
                    .passes(
                        "outside a loop",
                        at: "Sources/Idiom Consumer/Open.swift",
                        """
                        func open(_ entries: [Entry]) -> Entry? { entries.first { $0.isOpen } }
                        """
                    ),
                    .passes(
                        "by a comparison no key answers",
                        at: "Sources/Idiom Consumer/Scope.swift",
                        """
                        func covers(_ names: [Name], _ pointNames: [Name]) -> Bool {
                          names.contains(where: { name in pointNames.contains { name.matches($0) } })
                        }
                        func within(_ limits: [Int], _ values: [Int]) -> [Int] { limits.filter { limit in values.contains { $0 < limit } } }
                        """
                    ),
                    .breach(
                        "by equality beside another comparison",
                        at: "Sources/Idiom Consumer/Mixed.swift",
                        """
                        func kept(_ names: [Name], _ others: [Name]) -> [Name] {
                          names.filter { name in others.contains { $0.id == name.id && $0.matches(name) } }
                        }
                        """
                    ),
                    .outside(
                        "in a test file",
                        at: "Tests/Idiom Consumer Tests/Entries Tests.swift",
                        """
                        for name in names { #expect(entries.contains { $0.name == name }) }
                        """
                    ),
                ]
            )
        }
    }
#endif
