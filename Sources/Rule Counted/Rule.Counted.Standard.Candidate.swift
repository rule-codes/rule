#if Command
    import Rule

    extension Rule.Counted.Standard {
        struct Candidate: Equatable {
            let spelled: Swift.String
            let protocols: Swift.Set<Swift.String>
            let associated: [Swift.String: Swift.String]
            var needs: [Swift.String: Swift.Set<Swift.String>] = [:]
        }
    }
#endif
