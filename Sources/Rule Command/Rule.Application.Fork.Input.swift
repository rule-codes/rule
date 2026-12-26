#if Command
    package import Command
    import Console
    import File_System
    import Git
    import JSON
    import Process
    import Process_Current
    import Product_Macro
    package import Rule
    import Rule_Composition
    import Rule_Fork

    extension Rule.Application.Fork {
        // UNFROZEN: the command will gain options.
        @Memberwise
        package struct Input: Sendable, Command::Command.`Protocol` {
            package var directory: [Swift.String] = []
            package var work: Swift.String = ""
            package var output: Swift.String = ""
            package var inventory: Swift.String = ""
            package var seed: Swift.Int = 1
            package var from: Swift.Int = 0
            package var count: Swift.Int = Rule::Rule.Fork.Input.checked
            package var minutes: Swift.Int = 60
        }
    }

    extension Rule.Application.Fork.Input {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "input",
                abstract: "Give the fork and its untouched original the same input, made from a seed, and compare what comes out.",
                discussion: """
                    What a fork's repository holds: the folder `Tests/Same Input`, which is no target of its manifest. Its Swift \
                    files are one program that uses only the original's public API; a link in the folder is followed, so it can take the original's \
                    test sources. The command builds it in release twice, over the \
                    original at the matched tag and over the fork, and adds one file to both, which gives the program these types:

                    `Random`, a generator with a stated seed: `next()`, `number(1...9)`, `chance(20)` in percent, `pick(list)`. Take \
                    every choice from it, and nothing from the clock, the environment or the order of a Set.
                    `Same`, the program itself. main.swift is one call:

                        Same(
                            make: { random in Page(&random) },
                            show: { page in page.text },
                            causes: [("an empty value", { page in page.filled })],
                            operations: [("render", { page in try render(page) })]
                        ).run()

                    `make` makes one input; `show` writes it for a report. An operation gives all it found out as text, places and \
                    types included: what the text leaves out is not compared. An operation that throws refuses the input. Where it \
                    gave something before it threw, it throws `Refusal(given: [first, second], error: error)`. `waited { await … }` runs \
                    asynchronous work. Take valid and broken inputs, the edges of each number and text, and each option of the API.

                    Where the original does not compile on a platform, the folder also holds `original-linux.patch` (or \
                    `original-macos.patch`, `original-windows.patch`), which `git apply` puts on the original there before the \
                    build. It changes only what the compiler needs, and nothing the original does.

                    Both sides are built with the default traits of the fork's manifest. To compare code behind another trait, the \
                    folder holds a file `traits`, one trait name on each line. It is the whole list both sides are built with, in place \
                    of the defaults, so name each default that is wanted too, or the line `default` for all of them; an empty file \
                    builds both without any trait. Each name must be a trait of the original and of the fork.

                    How it compares. Input number n is the same on both sides and on each system. A difference is another text, a \
                    refusal on one side alone, or an end of the process, also by an input that takes longer than 20 seconds. The \
                    rest of the inputs still runs.

                    Before any cause is tried, each input that differs runs again as it is on both sides. One that then agrees gets no \
                    cause: its difference did not come back, which a race in the fork can do, so it stays a gap of its own. Its message \
                    shows what both sides gave in the first pass, whose full texts the command keeps in the work directory, and says how \
                    many of these inputs lie next to another of them.

                    An accepted difference is known by its cause, never by its place. A cause has a name and a function that takes it \
                    out of an input and leaves the rest. The command runs each input that differs again without a cause: only when \
                    both sides then agree in every operation did that cause make the difference. When several are needed, all of them \
                    are named. A second difference in the same input stays, and is a gap. So keep the function narrow, and check \
                    that it does not break the input: an input that both sides then refuse agrees too. The README lists each cause \
                    under `## What differs from …` as "- input `an empty value`: reason". Two causes need no function. Where both sides refuse: `another message`, when only \
                    the words of the error differ, and `another result before a refusal`, when one side gave more results than the other before it \
                    and the results both gave are the same. A gap is an input no cause explains, \
                    a cause that the README does not list, and a listed cause \
                    that no input shows, judged from 10000 inputs on: so let `make` give each listed cause often enough.

                    How to work. Run it with --count 1000 and read the gaps: each shows its input and both answers. Judge each \
                    difference as F5 of the judgement text rule-codes-forks says: repair a fault of ours where it is, with a test \
                    there; name a cause and list it where a standard decides or Coen accepted it. Then run --count 100000 once, and \
                    put a fault in the fork on purpose to see that it is found. `rule codes fork eval` takes the same program as its \
                    load, each operation by itself, where neither side holds benchmarks. The fork's check runs this command with its defaults.

                    --output takes the gaps as JSON Lines. The exit status is 0 without a gap, 1 with one, 2 when it could not run. \
                    A fork without the folder has no such test: the command says so and exits 0.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.work,
                    name: .long(.literal("work")),
                    placeholder: "directory",
                    help: .init(abstract: "Where the fork gets a directory for both programs (default: under TMPDIR).")
                )
                Command::Command.Option(
                    \.output,
                    name: .long(.literal("output")),
                    placeholder: "file",
                    help: .init(abstract: "The file the gaps are written to, as JSON Lines.")
                )
                Command::Command.Option(
                    \.inventory,
                    name: .long(.literal("inventory")),
                    placeholder: "path",
                    help: .init(abstract: Rule.Inventory.help)
                )
                Command::Command.Option(
                    \.seed,
                    name: .long(.literal("seed")),
                    placeholder: "number",
                    help: .init(abstract: "The seed of all inputs (default: 1).")
                )
                Command::Command.Option(
                    \.from,
                    name: .long(.literal("from")),
                    placeholder: "number",
                    help: .init(abstract: "The first input (default: 0).")
                )
                Command::Command.Option(
                    \.count,
                    name: .long(.literal("count")),
                    placeholder: "count",
                    help: .init(abstract: "How many inputs (default: 10000).")
                )
                Command::Command.Option(
                    \.minutes,
                    name: .long(.literal("minutes")),
                    placeholder: "count",
                    help: .init(abstract: "How long it may take (default: 60).")
                )
                Command::Command.Positional<Self, Swift.String>.Many(
                    \.directory,
                    name: "directory",
                    placeholder: "directory",
                    arity: .atLeast(0),
                    help: .init(abstract: "The fork's checkout (default: the current directory).")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                Process.Exit.normal(try await compare(directory.first ?? ".") ? 1 : 0)
            } catch {
                Console.Output.error("rule codes fork input: \(error)\n")
                Process.Exit.normal(2)
            }
        }
    }

    extension Rule.Application.Fork.Input {
        typealias Answer = Rule::Rule.Fork.Input.Answer
        typealias Answers = Rule::Rule.Fork.Input.Answers
        typealias Gap = Rule::Rule.Fork.Input.Gap

        private func compare(_ directory: Swift.String) async throws(Rule::Rule.Error) -> Swift.Bool {
            let started = Swift.ContinuousClock.now
            let end = started.advanced(by: .seconds(minutes * 60))
            let (subject, checkout) = try await Rule.Application.Fork.subject(of: directory, inventory: inventory)
            let folder = "\(checkout)/\(Rule::Rule.Fork.Input.folder)"
            guard Rule.CI.Command.text(atPath: "\(folder)/main.swift") != nil else {
                print("rule codes fork input: \(subject.repository) holds no \(Rule::Rule.Fork.Input.folder)/main.swift, so nothing was compared")
                return false
            }
            let work = try Rule.Application.Fork.work(self.work, tool: "input", for: subject.repository.description)
            let name = Rule.Application.Fork.Eval.name(of: subject.upstream)
            try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                try Rule.Application.Compose.make("\(work)/upstream")
                try Rule.Application.Fork.clone(subject.upstream, at: subject.matches, to: "\(work)/upstream/\(name)")
            }
            if try await Side.adapt("\(work)/upstream/\(name)", with: folder, until: end) {
                print("rule codes fork input: the original takes \(Side.patch) first")
            }
            try await Side.lay("\(work)/upstream/\(name)", with: folder, into: "\(work)/original")
            try await Side.lay(checkout, with: folder, into: "\(work)/fork")
            async let first = Self.built("\(work)/original", seed: seed, until: end)
            async let second = Self.built("\(work)/fork", seed: seed, until: end)
            let sides = (original: try await first.get(), fork: try await second.get())
            let ready = Swift.ContinuousClock.now
            let found = try await Self.gaps(sides, from: from, count: count)
            let accepted = Rule.Application.Fork.accepted(of: checkout)
            var review = accepted.review(found)
            if count < Rule::Rule.Fork.Input.checked { review.stale = [] }
            for gap in found {
                print("input\(review.accepted.contains(gap) ? " (listed in the README)" : ""): \(gap.message)")
            }
            for difference in review.stale { print(difference.message) }
            let lines = found.map { $0.json(of: subject, listed: review.accepted.contains($0)).serialize() + "\n" } + review.stale.map { $0.json(of: subject).serialize() + "\n" }
            if !output.isEmpty { try Rule.Application.Compose.write(lines.joined(), at: output) }
            let differing = Swift.Set(found.flatMap(\.numbers)).count
            print(
                "rule codes fork input: \(subject.repository)@\(subject.revision.description.prefix(12)) beside \(subject.upstream) \(subject.matches): "
                    + "inputs \(from) to \(from + count - 1) of seed \(seed), \(sides.fork.operations.count) operations, \(differing) inputs differ, "
                    + "\(review.accepted.count) accepted causes, \(review.unlisted.count) gaps, \(review.stale.count) listed without an input, in "
                    + "\((ready - started).components.seconds) s to build and \((Swift.ContinuousClock.now - ready).components.seconds) s to run"
            )
            return !review.unlisted.isEmpty || !review.stale.isEmpty
        }

        private static func built(
            _ directory: Swift.String,
            seed: Swift.Int,
            until end: Swift.ContinuousClock.Instant
        ) async -> Swift.Result<Side, Rule::Rule.Error> {
            do throws(Rule::Rule.Error) { return .success(try await Side(built: directory, seed: seed, until: end)) } catch { return .failure(error) }
        }

        private static func both(
            _ sides: (original: Side, fork: Side),
            _ cases: [(number: Swift.Int, without: [Swift.Int])],
            showing: Swift.Bool = false
        ) async throws(Rule::Rule.Error) -> (original: Answers, fork: Answers) {
            (try await sides.original.answers(cases, showing: showing).get(), try await sides.fork.answers(cases, showing: showing).get())
        }

        static func gaps(_ sides: (original: Side, fork: Side), from first: Swift.Int, count: Swift.Int) async throws(Rule::Rule.Error) -> [Gap] {
            let theirs = try await sides.original.answers(from: first, count: count).get()
            let ours = try await sides.fork.answers(from: first, count: count).get()
            var differing = theirs.differing(from: ours)
            let again = try await both(sides, differing.map { ($0, []) })
            let gone = differing.filter { again.original.cases[$0] == again.fork.cases[$0] }
            differing.removeAll(where: Swift.Set(gone).contains)
            let kept: Kept = { numbers in
                let original = sides.original.texts(of: numbers, from: first, count: count)
                let fork = sides.fork.texts(of: numbers, from: first, count: count)
                return { (theirs.whole($0, from: original), ours.whole($0, from: fork)) }
            }
            var causes: [Swift.String: Swift.Set<Swift.Int>] = [:]
            var left = differing.filter { !Self.explained($0, by: [], (theirs, ours), into: &causes) }
            let all = Swift.Array(sides.fork.causes.indices)
            for cause in all where !left.isEmpty {
                let answers = try await both(sides, left.map { ($0, [cause]) })
                left.removeAll { Self.explained($0, by: [sides.fork.causes[cause]], answers, into: &causes) }
            }
            for isLast in [false, true] {
                let several = try await Self.several(sides, left, all, isLast: isLast)
                for (number, needed, refused) in several {
                    for cause in refused.union(needed.map { sides.fork.causes[$0] }) { causes[cause, default: []].insert(number) }
                }
                let known = Swift.Set(several.map(\.number))
                left.removeAll(where: known.contains)
            }
            return causes.sorted { $0.key < $1.key }.map { cause, numbers in
                let numbers = numbers.sorted()
                let named = numbers.prefix(3).map(Swift.String.init).joined(separator: ", ")
                return Gap(cause: cause, numbers: numbers, message: "\(cause): \(numbers.count) inputs, such as \(named)")
            } + (try await Self.vanished(sides, gone, kept)) + (try await Self.unexplained(sides, left, kept))
        }

        private typealias Kept = (Swift.Set<Swift.Int>) -> (Swift.Int) -> (original: [Answer], fork: [Answer])

        private static func vanished(_ sides: (original: Side, fork: Side), _ numbers: [Swift.Int], _ kept: Kept) async throws(Rule::Rule.Error) -> [Gap] {
            let first = Swift.Array(numbers.prefix(Self.shown))
            let inputs = try await sides.fork.answers(first.map { ($0, []) }, showing: true).get().inputs
            let texts = kept(Swift.Set(first))
            let known = Swift.Set(numbers)
            let near = numbers.count { known.contains($0 - 1) || known.contains($0 + 1) }
            let shown = Swift.Set(first)
            return numbers.map { number in
                var message = "input \(number) did not come back (\(numbers.count) did not come back, \(near) of them next to another)"
                if shown.contains(number) {
                    let answers = texts(number)
                    if let told = Answer.told(answers.original, answers.fork, of: sides.fork.operations) {
                        message += ", \(told); the input: \(Answer.cut(inputs[number] ?? ""))"
                    }
                }
                return Gap(cause: "", numbers: [number], message: message)
            }
        }

        private static func explained(
            _ number: Swift.Int,
            by cause: [Swift.String],
            _ answers: (original: Answers, fork: Answers),
            into causes: inout [Swift.String: Swift.Set<Swift.Int>]
        ) -> Swift.Bool {
            guard let refused = answers.original.refused(beside: answers.fork, on: number) else { return false }
            for name in refused.union(cause) { causes[name, default: []].insert(number) }
            return true
        }

        private static func several(
            _ sides: (original: Side, fork: Side),
            _ numbers: [Swift.Int],
            _ all: [Swift.Int],
            isLast: Swift.Bool
        ) async throws(Rule::Rule.Error) -> [(number: Swift.Int, causes: [Swift.Int], refused: Swift.Set<Swift.String>)] {
            guard !numbers.isEmpty else { return [] }
            var needed: [(number: Swift.Int, causes: [Swift.Int], refused: Swift.Set<Swift.String>)] = []
            let without = try await both(sides, numbers.map { ($0, all) })
            for number in numbers {
                if let refused = without.original.refused(beside: without.fork, on: number, isLast: isLast) { needed.append((number, all, refused)) }
            }
            for cause in all where !needed.isEmpty {
                let answers = try await both(sides, needed.map { ($0.number, $0.causes.filter { $0 != cause }) })
                for index in needed.indices {
                    guard let refused = answers.original.refused(beside: answers.fork, on: needed[index].number, isLast: isLast) else { continue }
                    needed[index].causes.removeAll { $0 == cause }
                    needed[index].refused = refused
                }
            }
            return needed
        }

        static let shown = 20

        private static func unexplained(_ sides: (original: Side, fork: Side), _ numbers: [Swift.Int], _ kept: Kept) async throws(Rule::Rule.Error) -> [Gap] {
            let all = Swift.Array(sides.fork.causes.indices)
            let first = Swift.Array(numbers.prefix(Self.shown))
            let answers = try await both(sides, first.map { ($0, all) }, showing: true)
            let texts = kept(Swift.Set(first))
            let shown = Swift.Set(first)
            return numbers.map { number in
                var message = "input \(number) differs"
                if shown.contains(number) {
                    let input = Answer.cut(answers.fork.inputs[number] ?? "")
                    let without = Answer.told(answers.original.cases[number] ?? [], answers.fork.cases[number] ?? [], of: sides.fork.operations)
                    if let without {
                        message = "input \(number) without any cause, \(without); the input: \(input)"
                    } else {
                        let before = texts(number)
                        if let told = Answer.told(before.original, before.fork, of: sides.fork.operations) {
                            message += " with its causes, \(told)"
                        }
                    }
                }
                return Gap(cause: "", numbers: [number], message: message)
            }
        }
    }
#endif
