import Rule

extension Rule.Application.Lint.Growth {
    package struct Issue: Sendable, Hashable {
        package let repository: Swift.String
        package let number: Swift.String
    }
}

extension Rule.Application.Lint.Growth.Issue {
    static func named(in message: Swift.String) -> [Self] {
        message.split { !($0.isLetter || $0.isNumber || "_.-/#".contains($0)) }.compactMap { word in
            let parts = word.split(separator: "#", omittingEmptySubsequences: false)
            guard parts.count == 2 else { return nil }
            let number = parts[1].prefix(while: \.isNumber)
            let path = parts[0].split(separator: "/", omittingEmptySubsequences: false)
            guard !number.isEmpty, path.count == 2, path.allSatisfy({ !$0.isEmpty }) else { return nil }
            return Self(repository: Swift.String(parts[0]), number: Swift.String(number))
        }
    }

    static func state(of issue: Self) async -> State {
        let answer = await Rule.Application.Sweep.Claim.gh(
            ["api", "repos/\(issue.repository)/issues/\(issue.number)", "--jq", ".state"]
        )
        guard answer.code == 0 else { return .unread }
        return State(rawValue: Swift.String(answer.out.filter { !$0.isWhitespace })) ?? .unread
    }
}
