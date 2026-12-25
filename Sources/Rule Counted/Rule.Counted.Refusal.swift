#if Command
    internal import Rule

    extension Rule.Counted {
        package struct Refusal: Swift.Error, Sendable, Hashable {
            package let declaration: Swift.String
            package let reason: Swift.String
            package let detail: Swift.String?

            package init(declaration: Swift.String, reason: Swift.String, detail: Swift.String? = nil) {
                self.declaration = declaration
                self.reason = reason
                self.detail = detail
            }
        }
    }

    extension Rule.Counted.Refusal {
        package static let same = "its call is the same as another declaration's, and no standard type tells them apart"
        package static let unprinted = "its call printed no count"
        package static let refused = "the compiler refused its call"
        package static let stopped = "its call stopped the run"
        package static let timedOut = "its call timed out"
        package static let threw = "no value to call it with: the one built for it threw"
        package static let silent = "its hand-written call printed no count"
        package static let unbuilt = "its hand-written file does not compile"
        package static let unbound = "its owner is generic in a way the tool cannot read, so no type fills a generic parameter of its call"
    }

    extension Rule.Counted.Refusal {
        package static func refused(growth message: Swift.String?) -> Swift.String {
            "the compiler refused its call with a collection or string of \(Rule.Counted.Growth.size) elements" + (message.map { ": \($0)" } ?? "")
        }
    }

    extension Rule.Counted.Refusal {
        package static func reason(refused message: Swift.String?) -> Swift.String {
            guard let message, message.hasPrefix("generic parameter '"), message.hasSuffix("' could not be inferred") else { return refused }
            return unbound
        }
    }
#endif
