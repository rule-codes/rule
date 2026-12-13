internal import Rule

extension Rule.Shader {
    package struct Generated: Sendable {
        // swift-linter:disable:next raw concept
        // REASON: a path inside the repository as Git lists it, written with / on every platform; looked at File.Path.
        package var path: Swift.String
        package var current: Swift.String
        package var wanted: Swift.String
    }
}

extension Rule.Shader.Generated {

    package var fresh: Swift.Bool { current == wanted }
}
