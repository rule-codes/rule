import File_System

extension Fixture {
    /// `path` spelled the way the validation's own path type spells it,
    /// with the platform's native separators.
    static func native(_ path: Swift.String) throws(File.Path.Error) -> Swift.String {
        try File.Path(path).description
    }
}
