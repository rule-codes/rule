#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `client contract Tests` {
            @Test
            func `a principal, a closure output and any Error are each flagged`() {
                let findings = Lint.Rule.`client contract`.findings(
                    """
                    extension Census.Survey {
                        @Interface
                        public struct Client: Client.Interface {
                            public protocol Interface {
                                func open(session: Session.ID) async throws(Failure) -> Survey
                                func follow(question: Question.ID) async throws(Failure) -> (Answer) -> Void
                                func ask(_ question: Question) async throws(any Error) -> Answer
                            }
                        }
                    }
                    """,
                    at: "Sources/Census/Census.Survey.Client.swift"
                )
                #expect(findings.count == 3)
                #expect(findings.first?.message.contains("takes the principal `session: Session.ID`") == true)
            }

            @Test
            func `a struct not named for a client, or without @Interface, is not judged`() {
                let findings = Lint.Rule.`client contract`.findings(
                    """
                    public struct Client {
                        public protocol Interface { func open(user: User.ID) async throws -> Survey }
                    }
                    @Interface
                    public struct Mail: Mail.Interface {
                        public protocol Interface { func send(to user: User.ID, file: URL) async throws }
                    }
                    """,
                    at: "Sources/Census/Census.Mail.swift"
                )
                #expect(findings.isEmpty)
            }
        }
    }
#endif
