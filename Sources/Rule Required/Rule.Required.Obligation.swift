package import Rule

extension Rule.Required {
    package struct Obligation: Hashable, Sendable {
        package let declaration: Swift.String
        package let kind: Kind
        package let detail: Swift.String
        package let file: Swift.String
        package let line: Swift.Int
        package let place: Swift.String
        package let state: State

        package init(
            declaration: Swift.String,
            kind: Kind,
            detail: Swift.String,
            file: Swift.String,
            line: Swift.Int,
            place: Swift.String,
            state: State
        ) {
            self.declaration = declaration
            self.kind = kind
            self.detail = detail
            self.file = file
            self.line = line
            self.place = place
            self.state = state
        }
    }
}

extension Rule.Required.Obligation {
    package var advice: Swift.String {
        switch kind {
        case .example: "write one in \"\(place)\": call it and expect a known answer\(detail)"
        case .law: "write one in \"\(place)\": run the law suite\(detail)"
        case .trip: "write one in \"\(place)\": turn a value into a known text and back\(detail)"
        case .refusal: "write one in \"\(place)\": \(detail)"
        case .snapshot: "write one in \"\(place)\": compare \(detail) with the whole text or list, written in the test"
        }
    }
}

extension Rule.Required.Obligation {
    package var broken: Swift.String? {
        if case .met = state { return nil }
        return kind == .snapshot ? "J3" : "J1"
    }
}
