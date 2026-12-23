#if Command
    import Rule

    import struct Swift.String

    extension StringProtocol {
        internal var trimmedWhitespace: String {
            var text = Substring(self)
            while let first = text.first, first.isWhitespace {
                text = text.dropFirst()
            }
            while let last = text.last, last.isWhitespace {
                text = text.dropLast()
            }
            return String(text)
        }

        internal var finalPathComponent: String {
            guard let separator = lastIndex(of: "/") else { return String(self) }
            return String(self[index(after: separator)...])
        }

        internal var directoryPortion: String {
            guard let separator = lastIndex(of: "/") else { return "" }
            return String(self[..<separator])
        }
    }
#endif
