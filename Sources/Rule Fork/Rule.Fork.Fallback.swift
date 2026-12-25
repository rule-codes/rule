#if Command
    import Git
    package import JSON
    package import Rule

    extension Rule.Fork {
        package struct Fallback: Swift.Sendable, Swift.Hashable {
            package var difference: Difference
            package var standing: Standing

            package init(difference: Difference, standing: Standing) {
                self.difference = difference
                self.standing = standing
            }
        }
    }

    extension Rule.Fork.Fallback {
        package var message: Swift.String {
            "README line \(difference.line): \(standing.message): \(difference.text)"
        }

        package func json(of subject: Rule.Fork.Oracle.Subject) -> JSON {
            .object([
                ("repository", .string(subject.repository.description)),
                ("revision", .string(subject.revision.description)),
                ("upstream", .string(subject.upstream)),
                ("matches", .string(subject.matches)),
                ("tag", .string(subject.tag)),
                ("kind", .string(Rule.Fork.Difference.Kind.fallback.rawValue)),
                ("listed", .bool(!standing.fails)),
                ("symbol", .string(difference.subject)),
                ("line", .number(difference.line)),
                ("message", .string(message)),
            ])
        }

        package static func summary(_ fallbacks: [Self], of subject: Rule.Fork.Oracle.Subject) -> Swift.String? {
            guard !fallbacks.isEmpty else { return nil }
            let named = fallbacks.map { "`\($0.difference.subject)`" }.joined(separator: ", ")
            return "\(subject.repository): not finished: it falls back to the upstream's engine in \(named)"
        }
    }
#endif
