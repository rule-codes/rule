#if Command
    package import Rule

    extension Rule {
        package enum Index {}
    }

    extension Rule.Index {
        package static func path(record: Swift.String) -> Swift.String { "records/\(record.suffix(2))/\(record)" }
    }
#endif
