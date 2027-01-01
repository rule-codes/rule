public struct Rule: Hashable, Sendable {
    public let id: String
    public let statement: String
    public let reason: String?
    public let basis: Basis
    public let fix: String?
    public let cases: [Case]
    public let check: Check

    public init(
        _ id: String,
        statement: String,
        reason: String?,
        basis: Basis,
        fix: String?,
        cases: [Case] = [],
        check: Check
    ) {
        self.id = id
        self.statement = statement
        self.reason = reason
        self.basis = basis
        self.fix = fix
        self.cases = cases
        self.check = check
    }
}

extension Rule {
    public var isShownBefore: Bool {
        switch check {
        case .none, .wanted, .detector(_, repair: .expensive): true
        case .detector(_, repair: .cheap): false
        }
    }

    public func message(_ found: String? = nil, here: String? = nil, fix: String? = nil) -> String {
        let repair = (fix ?? self.fix).map { "Fix: \($0)" }
        let body = [found, statement, reason, here, repair].compactMap(\.self).joined(separator: " ")
        return "\(head(citing: nil)): \(body)"
    }

    public func message(case name: String, _ values: [String: String] = [:]) -> String {
        guard let found = cases.first(where: { $0.name == name }) else { return message() }
        return "\(head(citing: found.citations)): \(found.text(values))"
    }

    private func head(citing citations: [String]?) -> String {
        let own = if case .judgement(let citation?) = basis { [citation] } else { [String]() }
        return "[\(id)]" + (citations ?? own).map { " [\($0)]" }.joined()
    }
}
