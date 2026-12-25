#if Command
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Inventory {
        @Suite struct Test {
            typealias Answer = (text: Swift.String?, said: Swift.String, again: Swift.Bool)

            static let unavailable = "curl: (22) The requested URL returned error: 503"

            static func retrying(_ attempt: () async throws(Rule.Error) -> Answer) async throws(Rule.Error) -> Swift.String {
                try await Rule.Inventory.retrying(
                    "rule.codes' inventory",
                    from: "https://rule.codes/inventory",
                    option: "--inventory",
                    pause: .zero,
                    attempt
                )
            }

            @Test func `the baseline read of a fork is that of the version it matches now, not of an earlier one`() throws {
                let (first, second) = (Swift.String(repeating: "a", count: 40), Swift.String(repeating: "b", count: 40))
                let text =
                    #"{"placement":[{"repository":"rule-forks/kit","class":"fork","matches":"6.1.0","baseline":"\#(second)","baselines":[{"version":"6.0.1","commit":"\#(first)"},{"version":"6.1.0","commit":"\#(second)"}]}]}"#
                #expect(try Rule.Inventory(Swift.Array(text.utf8))["rule-forks/kit"]?.baseline == second)
            }

            @Test(.timeLimit(.minutes(1))) func `a fetch that answers 503 once and then answers well succeeds`() async throws {
                var answers = 0
                let text = try await Self.retrying { () async throws(Rule.Error) -> Answer in
                    answers += 1
                    guard answers > 1 else {
                        return (nil, Self.unavailable, Rule.Inventory.transient(status: 22, said: Self.unavailable))
                    }
                    return ("{\"placement\": []}", "", false)
                }
                #expect(text == "{\"placement\": []}")
                #expect(answers == 2)
            }

            @Test(.timeLimit(.minutes(1))) func `a fetch that always fails is unmeasured after every attempt`() async {
                var answers = 0
                let error = await #expect(throws: Rule.Error.self) {
                    _ = try await Self.retrying { () async throws(Rule.Error) -> Answer in
                        answers += 1
                        return (nil, Self.unavailable, true)
                    }
                }
                #expect(answers == Rule.Inventory.attempts)
                guard case .unmeasured = error else {
                    Issue.record("\(error.map { "\($0)" } ?? "no error") is not unmeasured")
                    return
                }
                #expect("\(error.map { "\($0)" } ?? "")".hasPrefix("UNMEASURED: cannot read rule.codes' inventory"))
            }

            @Test(.timeLimit(.minutes(1))) func `a refused connection is tried again and then unmeasured`() async {
                var answers = 0
                let error = await #expect(throws: Rule.Error.self) {
                    _ = try await Self.retrying { () async throws(Rule.Error) -> Answer in
                        answers += 1
                        let said = "curl ended exited(7): curl: (7) Failed to connect to 127.0.0.1 port 9"
                        return (nil, said, Rule.Inventory.transient(status: 7, said: said))
                    }
                }
                let text = error.map { "\($0)" } ?? ""
                #expect(answers == Rule.Inventory.attempts)
                #expect(text.hasPrefix("UNMEASURED: cannot read rule.codes' inventory"))
                #expect(text.contains("\(Rule.Inventory.attempts) of \(Rule.Inventory.attempts) attempts"))
            }

            @Test(.timeLimit(.minutes(1))) func `an answer that says there is nothing is not tried again`() async {
                var answers = 0
                await #expect(throws: Rule.Error.self) {
                    _ = try await Self.retrying { () async throws(Rule.Error) -> Answer in
                        answers += 1
                        let said = "curl: (22) The requested URL returned error: 404"
                        return (nil, said, Rule.Inventory.transient(status: 22, said: said))
                    }
                }
                #expect(answers == 1)
            }

            @Test func `a timeout, a refusal and a server error are tried again`() {
                #expect(Rule.Inventory.transient(status: 28, said: "curl: (28) Operation timed out"))
                #expect(Rule.Inventory.transient(status: 7, said: "curl: (7) Failed to connect"))
                #expect(Rule.Inventory.transient(status: 22, said: Self.unavailable))
                #expect(!Rule.Inventory.transient(status: 22, said: "curl: (22) The requested URL returned error: 404"))
                #expect(!Rule.Inventory.transient(status: 3, said: "curl: (3) URL rejected"))
            }
        }
    }
#endif
