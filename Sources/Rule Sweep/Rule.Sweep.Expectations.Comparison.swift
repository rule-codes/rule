import Rule

extension Rule.Sweep.Expectations {
    struct Comparison {
        let before: [Test]
        let after: [Test]
        let gone: Swift.Set<Swift.String>
        let fresh: Swift.Set<Swift.String>
        let removed: Swift.Set<Swift.String>
        let changed: Swift.Set<Swift.String>

        init(
            before: [Test],
            after: [Test],
            earlier: Declared,
            later: Declared
        ) {
            self.before = Self.reaching(before)
            self.after = Self.reaching(after)
            let old = before.reduce(into: Swift.Set(earlier.bodies.keys)) { $0.formUnion($1.names) }
            let new = after.reduce(into: Swift.Set(later.bodies.keys)) { $0.formUnion($1.names) }
            gone = old.subtracting(new)
            fresh = new.subtracting(old)
            removed = Swift.Set(earlier.bodies.keys).subtracting(later.bodies.keys).subtracting(earlier.names(renamedIn: later))
            changed = Swift.Set(earlier.bodies.keys).union(later.bodies.keys).filter { earlier.bodies[$0] != later.bodies[$0] }
        }
    }
}

extension Rule.Sweep.Expectations.Comparison {
    typealias Check = Rule.Sweep.Expectations.Check
    typealias Test = Rule.Sweep.Expectations.Test
    typealias Entry = Rule.Sweep.Expectations.Entry
    typealias Bag = Rule.Sweep.Expectations.Bag
    typealias Loss = Rule.Sweep.Expectations.Loss
    typealias Word = Rule.Sweep.Expectations.Word

    private static func reaching(_ tests: [Test]) -> [Test] {
        var tests = tests
        for _ in 0..<3 {
            let helpers = tests.lazy.filter { !$0.isTest }.reduce(into: [Swift.String: Swift.Set<Swift.String>]()) { $0[$1.name, default: []].formUnion($1.reach) }
            for index in tests.indices {
                for name in tests[index].reach { tests[index].reach.formUnion(helpers[name] ?? []) }
            }
        }
        return tests
    }

    func losses() -> [Loss] {
        let partners = pairs()
        var spare = after.map { ($0.checks + $0.arguments).map { Entry($0, hiding: fresh) } }
        var left = before.map { ($0.checks + $0.arguments).map { Entry($0, hiding: gone) } }
        for hiding in [false, true] {
            for index in before.indices {
                guard let partner = partners[index] else { continue }
                left[index].removeAll { take($0, from: &spare[partner], hiding: hiding) }
            }
        }
        for index in before.indices {
            for place in left[index].isEmpty ? [] : places(of: before[index], partner: partners[index]) {
                left[index].removeAll { entry in
                    guard let match = spare[place].firstIndex(where: { $0.check.written == entry.check.written }) else { return false }
                    spare[place].remove(at: match)
                    return true
                }
            }
        }
        let filled = after.indices.filter { !spare[$0].isEmpty }
        for index in before.indices where !left[index].isEmpty {
            left[index].removeAll { entry in filled.contains { take(entry, from: &spare[$0], hiding: false) } }
        }
        let written = spare
        let paired = Swift.Set(partners.compactMap { $0 })
        var losses: [Loss] = []
        for (index, test) in before.enumerated() {
            if let partner = partners[index] { losses += marks(from: test, to: after[partner]) }
            guard !left[index].isEmpty, test.isTest || partners[index] != nil || isCalled(test, by: partners) else { continue }
            let places = places(of: test, partner: partners[index])
            var lost: [Loss] = []
            let partner = partners[index].map { after[$0] }
            for entry in left[index] {
                if let (place, match) = closest(to: entry, among: places, in: spare) {
                    let new = spare[place].remove(at: match)
                    guard place == partners[index], let kind = kind(from: entry, to: new, in: test) else { continue }
                    lost.append(loss(kind, after[place], new.check.line, [entry.check]))
                } else if !isRemoved(entry.check, in: test, partner: partner),
                    !isKept(entry, in: places, written: written, paired: paired, isWhole: partner?.name != test.name)
                {
                    lost.append(loss(.expectation, test, entry.check.line, [entry.check]))
                }
            }
            if test.isTest, partners[index] == nil, lost.count == test.checks.count + test.arguments.count, lost.allSatisfy({ $0.kind == .expectation }) {
                losses.append(loss(.test, test, test.line, test.checks + test.arguments))
            } else {
                losses += lost
            }
        }
        return losses
    }

    private func loss(_ kind: Rule.Sweep.Expectations.Kind, _ test: Test, _ line: Swift.Int, _ checks: [Check]) -> Loss {
        Loss(file: test.file, line: line, kind: kind, test: test.name, keys: checks.map { $0.key() })
    }

    private func marks(from old: Test, to new: Test) -> [Loss] {
        var losses: [Loss] = []
        if old.disabled == nil, let line = new.disabled { losses.append(loss(.disabled, new, line, [])) }
        if old.known == nil, let line = new.known { losses.append(loss(.known, new, line, [])) }
        return losses
    }
}

extension Rule.Sweep.Expectations.Comparison {
    private func take(_ entry: Entry, from spare: inout [Entry], hiding: Swift.Bool) -> Swift.Bool {
        let match = spare.firstIndex {
            (hiding ? $0.key == entry.key : $0.raw == entry.raw) && $0.check.tolerance == entry.check.tolerance
        }
        guard let match else { return false }
        spare.remove(at: match)
        return true
    }

    private func places(of test: Test, partner: Swift.Int?) -> [Swift.Int] {
        [partner].compactMap { $0 } + relatives(of: test).filter { $0 != partner }
    }

    private func isCalled(_ helper: Test, by partners: [Swift.Int?]) -> Swift.Bool {
        before.indices.contains { partners[$0] != nil && before[$0].name != helper.name && before[$0].names.contains(helper.name) }
    }

    private func closest(to entry: Entry, among places: [Swift.Int], in spare: [[Entry]]) -> (place: Swift.Int, match: Swift.Int)? {
        let isArgument = entry.check.relation == .argument
        for place in places {
            var best: (score: Swift.Double, match: Swift.Int)?
            for (index, other) in spare[place].enumerated() where (other.check.relation == .argument) == isArgument {
                let score = Self.score(entry, other)
                if score >= 0.5, score > best?.score ?? 0 { best = (score, index) }
            }
            if let best { return (place, best.match) }
        }
        return nil
    }

    private static func score(_ old: Entry, _ new: Entry) -> Swift.Double {
        var score = Swift.max(old.words.likeness(new.words), old.written.likeness(new.written))
        if old.key.subject == new.key.subject { score += 1 }
        if old.key.relation == new.key.relation {
            if old.check.root == new.check.root { score += 0.3 }
            if !old.key.expected.isEmpty, old.key.expected == new.key.expected { score += 0.3 }
        }
        return score
    }

    private func kind(from old: Entry, to new: Entry, in test: Test) -> Rule.Sweep.Expectations.Kind? {
        if let narrow = old.check.tolerance, let wide = new.check.tolerance { return wide > narrow ? .tolerance : nil }
        let (was, now) = (old.key, new.key)
        guard was.relation != .other, now.relation != .other else { return nil }
        if now.relation.strength < was.relation.strength || isPart(now, of: was, written: new.check) { return .loosened }
        guard was.relation == now.relation, test.reach.isDisjoint(with: changed) else { return nil }
        if was.relation == .truth, was.subject != now.subject {
            let isFlipped = was.subject == [.name("!")] + now.subject || now.subject == [.name("!")] + was.subject
            return isFlipped ? .value : nil
        }
        return was.subject == now.subject && Self.differs(was.expected, now.expected) ? .value : nil
    }

    private func isPart(_ part: Check.Key, of whole: Check.Key, written: Check) -> Swift.Bool {
        let count = whole.subject.count
        guard whole.relation == .equal, part.relation == .equal, part.expected != whole.expected,
            whole.subject.contains(where: { $0.name?.isEmpty == false }),
            part.subject.count > count, part.subject.starts(with: whole.subject), part.subject[count] == .mark(".")
        else { return false }
        let rest = written.subject[count...]
        if rest.contains(where: { Self.parts.contains($0) }) { return true }
        let isSpelledOut = whole.expected.contains { $0.name != nil } && !part.expected.contains { $0.name != nil }
        return !isSpelledOut && !rest.contains { Self.conversions.contains($0) }
    }

    private static let parts: Swift.Set<Word> = [.name("count"), .name("first"), .name("last"), .name("isEmpty"), .name("prefix"), .name("suffix")]

    private static let conversions: Swift.Set<Word> = [.name("rawValue"), .name("description"), .name("underlying"), .name("map")]

    private static func joined(_ literals: [Word]) -> Swift.String {
        literals.map { if case .literal(let text) = $0 { text.filter { $0 != "\"" && $0 != "/" } } else { "" } }.joined()
    }

    private static func differs(_ old: [Word], _ new: [Word]) -> Swift.Bool {
        let was = old.filter(\.isLiteral)
        let now = new.filter(\.isLiteral)
        if !was.isEmpty || !now.isEmpty {
            guard Swift.Set(old.compactMap(\.name)) == Swift.Set(new.compactMap(\.name)) else { return false }
            return !was.isEmpty && !now.isEmpty && was != now && joined(was) != joined(now)
        }
        return old.count == new.count && old.filter(\.isMark) == new.filter(\.isMark) && old.last != new.last && old.last != .name("")
    }

    private func isRemoved(_ check: Check, in test: Test, partner: Test?) -> Swift.Bool {
        guard let partner, partner.name == test.name else { return !test.reach.isDisjoint(with: removed) }
        return !(check.relation == .argument ? test.names : check.names).isDisjoint(with: removed.intersection(gone))
    }

    private func isKept(
        _ entry: Entry,
        in places: [Swift.Int],
        written: [[Entry]],
        paired: Swift.Set<Swift.Int>,
        isWhole: Swift.Bool
    ) -> Swift.Bool {
        let check = entry.check
        let names = Swift.Set(check.expected.compactMap(\.name))
        let expected = Swift.Set(check.expected.filter(\.isLiteral))
        let isThrown = [.error, .failure].contains(check.relation)
        for place in after.indices where !written[place].isEmpty || !paired.contains(place) {
            let test = after[place]
            let literals = paired.contains(place) ? written[place].reduce(into: []) { $0.formUnion($1.check.literals) } : test.literals
            if isThrown, expected.isSubset(of: literals),
                written[place].contains(where: { $0.check.relation == check.relation && names.isSubset(of: $0.check.expected.compactMap(\.name)) })
            {
                return true
            }
            if check.literals.count > 1, written[place].contains(where: { holds(check, $0.check) }) { return true }
            guard places.contains(place) else { continue }
            if isWhole, test.checks.contains(where: { $0.relation == check.relation && $0.key(hiding: fresh).subject == entry.key.subject }) { return true }
            if !check.literals.isEmpty, check.literals.isSubset(of: literals), shares(check, test) { return true }
        }
        return false
    }

    private func holds(_ check: Check, _ other: Check) -> Swift.Bool {
        guard check.literals.isSubset(of: other.literals), other.relation.strength >= check.relation.strength else { return false }
        if check.relation == .argument { return other.relation == .argument }
        return 2 * check.names.intersection(other.names).count >= check.names.count
    }

    private func shares(_ check: Check, _ test: Test) -> Swift.Bool {
        let names = Swift.Set(check.names.map { gone.contains($0) ? "" : $0 })
        let others = Swift.Set(test.names.map { fresh.contains($0) ? "" : $0 })
        return Swift.Double(names.intersection(others).count) >= 0.6 * Swift.Double(names.count)
    }

    private func relatives(of test: Test) -> [Swift.Int] {
        let names = test.names.subtracting(gone)
        guard !names.isEmpty else { return [] }
        return after.indices.filter { 2 * names.intersection(after[$0].names).count >= names.count }
    }
}

extension Rule.Sweep.Expectations.Comparison {
    private func pairs() -> [Swift.Int?] {
        struct Place: Hashable {
            var file: Swift.String
            var name: Swift.String
        }
        var partners = [Swift.Int?](repeating: nil, count: before.count)
        var free = Swift.Set(after.indices)
        let old = Swift.Dictionary(grouping: before.indices) { Place(file: before[$0].file, name: before[$0].name) }
        let new = Swift.Dictionary(grouping: after.indices) { Place(file: after[$0].file, name: after[$0].name) }
        for (place, indices) in old {
            guard let others = new[place], others.count == indices.count else { continue }
            for (index, other) in zip(indices, others) {
                partners[index] = other
                free.remove(other)
            }
        }
        let candidates = free.sorted().map { (index: $0, bag: Bag(after[$0].words, hiding: fresh)) }
        var scores: [(score: Swift.Double, old: Swift.Int, new: Swift.Int)] = []
        for index in before.indices where partners[index] == nil {
            let bag = Bag(before[index].words, hiding: gone)
            for candidate in candidates {
                let bonus = after[candidate.index].name == before[index].name ? 0.3 : 0
                let score = bag.likeness(candidate.bag) + bonus
                if score >= 0.5 { scores.append((score, index, candidate.index)) }
            }
        }
        for pair in scores.sorted(by: { ($1.score, $0.old, $0.new) < ($0.score, $1.old, $1.new) })
        where partners[pair.old] == nil && free.contains(pair.new) {
            partners[pair.old] = pair.new
            free.remove(pair.new)
        }
        return partners
    }
}
