#if Command
    import Rule

    extension Rule.Sweep.Expectations {
        struct Entry: Sendable {
            let check: Check
            let raw: Check.Key
            let key: Check.Key
            let words: Bag
            let written: Bag

            init(_ check: Check, hiding names: Swift.Set<Swift.String>) {
                self.check = check
                raw = check.key()
                key = check.key(hiding: names)
                words = Bag(check.words, hiding: names)
                written = Bag(check.written, hiding: names)
            }
        }
    }
#endif
