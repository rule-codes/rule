extension Rule.Repository {
    public enum Name {}
}

extension Rule.Repository.Name {
    public static let longest = 200

    public static let devices: Swift.Set<Swift.String> = Swift.Set(
        ["CON", "PRN", "AUX", "NUL"] + (1...9).flatMap { ["COM\($0)", "LPT\($0)"] }
    )

    public static func refusal(_ component: Swift.Substring) -> Swift.String? {
        if let character = component.first(where: { "<>:\"\\|?*".contains($0) }) { return "`\(component)` has `\(character)`" }
        if component.hasSuffix(" ") { return "`\(component)` ends in a space" }
        if component.hasSuffix(".") { return "`\(component)` ends in a dot" }
        let stem = component.prefix { $0 != "." }.uppercased()
        return devices.contains(stem) ? "`\(component)` is the reserved device name \(stem)" : nil
    }
}
