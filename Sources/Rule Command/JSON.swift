#if Command
    import JSON

    extension JSON {
        func rows(named name: Swift.String) -> [JSON]? {
            array ?? self[name].array
        }
    }
#endif
