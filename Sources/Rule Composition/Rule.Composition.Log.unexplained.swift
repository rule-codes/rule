#if Command
    internal import Rule

    extension Rule.Composition.Log {
        package static func unexplained(in text: Swift.String) -> Swift.String {
            guard let error = unread(in: text) else { return "no reason was found in its log" }
            return "a report file could not be read: \(error)"
        }

        static func unread(in text: Swift.String) -> Swift.String? {
            for line in plain(text).split(separator: "\n") {
                for error in line.ranges(of: "error: Line ") {
                    let rest = line[error.upperBound...]
                    let digits = rest.prefix { $0.isASCII && $0.isNumber }
                    if !digits.isEmpty, rest.dropFirst(digits.count).hasPrefix(": ") { return Swift.String(line[error.lowerBound...].prefix(300)) }
                }
            }
            return nil
        }
    }
#endif
