#if Command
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

        static func linked(in text: Swift.String) -> [Self] {
            text.matches(of: /github\.com\/(?<owner>[A-Za-z0-9_.\-]+)\/(?<name>[A-Za-z0-9_.\-]+)\/issues\/(?<number>[0-9]+)/).map {
                Self(repository: "\($0.owner)/\($0.name)", number: Swift.String($0.number))
            }
        }

        static func state(of issue: Self) async -> State {
            await answer(of: issue).state
        }

        static func state(of issue: Self, at seconds: Swift.Int) async -> State {
            let answer = await answer(of: issue)
            return answer.state.standing(closed: answer.closed, at: seconds)
        }

        private static func answer(of issue: Self) async -> (state: State, closed: Swift.Int?) {
            let answer = await Rule.Application.Sweep.Claim.gh(
                ["api", "repos/\(issue.repository)/issues/\(issue.number)", "--jq", ".state, .closed_at // empty"]
            )
            guard answer.code == 0 else { return (.unread, nil) }
            return Self.answer(answer.out)
        }

        static func answer(_ text: Swift.String) -> (state: State, closed: Swift.Int?) {
            let words = text.split(whereSeparator: \.isWhitespace)
            let state = words.first.flatMap { State(rawValue: Swift.String($0)) } ?? .unread
            return (state, words.dropFirst().first.flatMap { Rule.Application.Sweep.Claim.seconds(Swift.String($0)) })
        }
    }
#endif
