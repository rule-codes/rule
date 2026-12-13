import JSON
import Rule

extension Rule.Application.Tag {
    struct Pin: Swift.Sendable, Swift.Equatable {
        var name: Swift.String
        var sha: Swift.String
        var tagged: Swift.Bool

        init(name: Swift.String, sha: Swift.String, tagged: Swift.Bool = true) {
            self.name = name
            self.sha = sha
            self.tagged = tagged
        }
    }
}

extension Rule.Application.Tag.Pin {
    var json: JSON {
        .object([("name", .string(name)), ("sha", .string(sha)), ("tagged", .bool(tagged))])
    }
}
