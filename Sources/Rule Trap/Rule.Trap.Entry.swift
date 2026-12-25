#if Command
    internal import Rule

    extension Rule.Trap {
        struct Entry: Hashable {
            var ranges: [Swift.String: Interval] = [:]
            var relations: Swift.Set<Relation> = []
        }
    }

    extension Rule.Trap.Entry {
        func met(_ other: Self) -> Self {
            .init(
                ranges: ranges.reduce(into: [:]) { met, one in met[one.key] = other.ranges[one.key].map { one.value.joined($0) } },
                relations: relations.intersection(other.relations)
            )
        }
    }
#endif
