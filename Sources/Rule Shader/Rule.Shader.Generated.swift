public import Rule

extension Rule.Shader {
    public struct Generated: Sendable {
        // swift-linter:disable:next raw concept
        // REASON: a path inside the repository as Git lists it, written with / on every platform; looked at File.Path.
        public var path: Swift.String
        public var current: Swift.String
        public var wanted: Swift.String
    }
}

extension Rule.Shader.Generated {

    public var fresh: Swift.Bool { current == wanted }
}
