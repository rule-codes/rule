extension Rule {
    public enum Module {}
}

extension Rule.Module {
    public static func name(of target: Swift.String) -> Swift.String {
        let name = Swift.String(target.map { $0.isLetter || $0.isNumber || $0 == "_" ? $0 : "_" })
        guard name.first?.isNumber == true else { return name }
        return "_" + name.dropFirst()
    }
}
