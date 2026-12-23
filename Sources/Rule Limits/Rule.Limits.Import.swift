#if Command
    package import Rule

    extension Rule.Limits {
        package struct Import: Hashable, Sendable {
            package let forbidden: Forbidden
            package let target: Swift.String
            package let place: Place?

            package init(_ forbidden: Forbidden, target: Swift.String, place: Place?) {
                self.forbidden = forbidden
                self.target = target
                self.place = place
            }
        }
    }

    extension Rule.Limits.Import {
        package static func findings(_ imports: Swift.Set<Self>) -> [Rule.Limits.Finding] {
            let placed = Swift.Set(imports.filter { $0.place != nil }.map { Self($0.forbidden, target: $0.target, place: nil) })
            return imports.filter { $0.place != nil || !placed.contains($0) }
                .map { Rule.Limits.Finding(code: .symbol, subject: $0.target, place: $0.place, advice: $0.forbidden.advice) }
                .sorted { ($0.subject, $0.place?.source ?? "", $0.place?.line ?? 0, $0.advice) < ($1.subject, $1.place?.source ?? "", $1.place?.line ?? 0, $1.advice) }
        }
    }
#endif
