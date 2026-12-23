#if Command
    import Rule

    extension Rule.Sweep.Expectations {
        struct Signature: Sendable, Hashable {
            let name: Swift.String
            let labels: [Swift.String]?
            let words: [Word]
        }
    }

    extension Rule.Sweep.Expectations.Signature {
        func takes(_ call: Rule.Sweep.Expectations.Call) -> Swift.Bool {
            guard name == call.name, let labels else { return false }
            var rest = labels[...]
            for label in call.labels {
                guard let index = rest.firstIndex(of: label) else { return false }
                rest = rest[(index + 1)...]
            }
            return true
        }
    }
#endif
