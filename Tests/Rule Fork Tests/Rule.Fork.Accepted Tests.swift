#if Command
    import Git
    import JSON
    import Path
    import Rule
    import Testing

    @testable import Rule_Fork

    @Suite struct `Rule.Fork.Accepted Tests` {
        typealias Accepted = Rule.Fork.Accepted
        typealias Difference = Rule.Fork.Difference
        typealias Oracle = Rule.Fork.Oracle
        typealias Surface = Rule.Fork.Surface

        static let readme = """
            # fixture-fork

            - missing `Outside.list`: an item above the heading is no difference.

            ## What differs from the upstream's package

            - missing `Box.value`: Swift does not take this
              on a static property.
            - test `ATests.testOld`: it tests internals.
            - target `MacroTests`: it needs forks that do not exist yet.
            - different `Box.count`: the fork has since closed this gap.
            - The floor is that of rule.codes.

            A paragraph of prose.

            ```swift
            - missing `Inside.fence`
            ```

            ## License

            - missing `License.text`
            """

        static let accepted = Accepted(readme: Self.readme)

        @Test func `an item under the heading that starts with a gap kind and a code span is checked, and any other is not checked`() {
            #expect(
                Self.accepted.differences == [
                    Difference(
                        kind: .missing,
                        subject: "Box.value",
                        line: 7,
                        text: "- missing `Box.value`: Swift does not take this on a static property."
                    ),
                    Difference(kind: .test, subject: "ATests.testOld", line: 9, text: "- test `ATests.testOld`: it tests internals."),
                    Difference(
                        kind: .target,
                        subject: "MacroTests",
                        line: 10,
                        text: "- target `MacroTests`: it needs forks that do not exist yet."
                    ),
                    Difference(
                        kind: .different,
                        subject: "Box.count",
                        line: 11,
                        text: "- different `Box.count`: the fork has since closed this gap."
                    ),
                    Difference(kind: nil, line: 12, text: "- The floor is that of rule.codes."),
                    Difference(kind: nil, line: 14, text: "A paragraph of prose."),
                    Difference(kind: nil, line: 16, text: "```swift - missing `Inside.fence` ```"),
                ]
            )
            #expect(Self.accepted.unchecked.map(\.line) == [12, 14, 16])
        }

        @Test func `a README without the heading lists no difference`() {
            #expect(Accepted(readme: "# fork\n\n- missing `Box.value`\n").differences.isEmpty)
        }

        @Test func `a surface gap the README lists gives no finding, one it does not list gives one, and a listed difference without a gap gives one`() {
            let listed = Surface.Gap(kind: .missing, module: "Box", symbol: "Box.value", message: "the fork declares no property Box.value")
            let unlisted = Surface.Gap(kind: .missing, module: "Box", symbol: "Box.other", message: "the fork declares no property Box.other")
            let review = Self.accepted.review([listed, unlisted])
            #expect(review.accepted == [listed])
            #expect(review.unlisted == [unlisted])
            #expect(review.stale.map(\.subject) == ["Box.count"])
        }

        @Test func `an item that names a platform lists its gap there and is no finding elsewhere`() {
            let accepted = Accepted(readme: "## What differs from it\n\n- different `Box.value` on Linux: it exists there alone.\n")
            #expect(accepted.differences.map(\.platform) == [.linux])
            let gap = Surface.Gap(kind: .different, module: "Box", symbol: "Box.value", message: "")
            #expect(accepted.review([gap], on: .linux).accepted == [gap])
            #expect(accepted.review([Surface.Gap](), on: .linux).stale.map(\.subject) == ["Box.value"])
            #expect(accepted.review([Surface.Gap](), on: .macOS).stale.isEmpty)
            #expect(accepted.review([gap], on: .macOS).unlisted == [gap])
        }

        @Test func `an oracle item is judged on the platform it names, and one without a platform on every platform`() {
            let accepted = Accepted(readme: "## What differs from it\n\n- test `ATests.testLinux` on Linux\n- test `ATests.testBoth`\n")
            let there = Oracle.Gap(kind: .test, symbol: "ATests.testLinux", message: "")
            let everywhere = Oracle.Gap(kind: .test, symbol: "ATests.testBoth", message: "")
            #expect(accepted.review([there, everywhere], on: .linux).accepted == [there, everywhere])
            #expect(accepted.review([Oracle.Gap](), on: .linux).stale.map(\.subject) == ["ATests.testLinux", "ATests.testBoth"])
            #expect(accepted.review([Oracle.Gap](), on: .macOS).stale.map(\.subject) == ["ATests.testBoth"])
            #expect(accepted.review([there, everywhere], on: .macOS).unlisted == [there])
            #expect(
                accepted.review([Oracle.Gap](), on: .linux).stale.first?.message
                    == "README line 3: the README lists test `ATests.testLinux` on Linux, and the tool finds no such gap"
            )
        }

        @Test func `a surface gap is listed by its symbol with or without its module, and only by its own kind`() {
            let accepted = Accepted(readme: "## What differs from it\n\n- missing `Box.Box.value`\n- added `Box.value`\n")
            let gap = Surface.Gap(kind: .missing, module: "Box", symbol: "Box.value", message: "")
            let review = accepted.review([gap])
            #expect(review.accepted == [gap])
            #expect(review.stale.map(\.kind) == [.added])
        }

        @Test func `a module with a star lists every surface gap of its kind in that module, and the module's name alone lists none`() {
            let gaps = [
                Surface.Gap(kind: .missing, module: "CBox", symbol: "box_open", message: ""),
                Surface.Gap(kind: .missing, module: "CBox", symbol: "box_s.size", message: ""),
                Surface.Gap(kind: .different, module: "CBox", symbol: "box_close", message: ""),
                Surface.Gap(kind: .missing, module: "Box", symbol: "Box.value", message: ""),
            ]
            let whole = Accepted(readme: "## What differs from it\n\n- missing `CBox.*`: the C module is gone.\n").review(gaps)
            #expect(whole.accepted == Swift.Array(gaps.prefix(2)))
            #expect(whole.unlisted == Swift.Array(gaps.suffix(2)))
            #expect(whole.stale.isEmpty)
            let bare = Accepted(readme: "## What differs from it\n\n- missing `CBox`\n- missing `Gone.*`\n").review(gaps)
            #expect(bare.accepted.isEmpty)
            #expect(bare.stale.map(\.subject) == ["CBox", "Gone.*"])
        }

        @Test func `an oracle gap is listed by its target, its test or suite, or its file or directory, and the surface's items are left to the surface`() {
            let accepted = Accepted(
                readme: """
                    ## What differs from it

                    - target `MacroTests`
                    - test `BTests`
                    - compile `Tests/CTests`
                    - missing `Box.value`
                    """
            )
            let gaps = [
                Oracle.Gap(kind: .target, symbol: "MacroTests", message: ""),
                Oracle.Gap(kind: .test, symbol: "BTests.testOne", message: ""),
                Oracle.Gap(kind: .compile, file: "Tests/CTests/One.swift", symbol: "uuid", message: ""),
                Oracle.Gap(kind: .test, symbol: "ATests.testNew", message: ""),
            ]
            let review = accepted.review(gaps)
            #expect(review.accepted == Swift.Array(gaps.prefix(3)))
            #expect(review.unlisted == [gaps[3]])
            #expect(review.stale.isEmpty)
            #expect(Accepted(readme: Self.readme).review([Oracle.Gap]()).stale.map(\.subject) == ["ATests.testOld", "MacroTests"])
        }

        @Test func `a listed gap is written as listed, and a listed difference without a gap as a finding of kind listed`() {
            let subject = Oracle.Subject(
                repository: .init(owner: "rule-forks", name: "a-b"),
                revision: Git.Object.ID(rawValue: "abc0000000000000000000000000000000000000")!,
                upstream: "https://github.com/a/b",
                matches: "1.2.3"
            )
            let gap = Surface.Gap(kind: .missing, module: "Box", symbol: "Box.value", message: "")
            let review = Self.accepted.review([gap])
            #expect(Swift.Bool(gap.json(of: subject, in: review)["listed"]) == true)
            #expect(Swift.Bool(gap.json(of: subject)["listed"]) == false)
            let stale = review.stale.first?.json(of: subject)
            #expect(stale.flatMap { Swift.String($0["kind"]) } == "listed")
            #expect(stale.flatMap { Swift.String($0["symbol"]) } == "Box.count")
            #expect(Self.accepted.unchecked.first.flatMap { Swift.String($0.json(of: subject)["kind"]) } == "unchecked")
        }
    }
#endif
