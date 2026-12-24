#if Command
    import Product_Macro
    package import Rule
    internal import Standard_Library_Extensions

    extension Rule.Sweep.XUnit {
        @Memberwise
        package struct Failure: Swift.Sendable, Swift.Hashable {
            package var suite: Swift.String
            package var name: Swift.String
            package var message: Swift.String
        }
    }

    extension Rule.Sweep.XUnit {
        package static func failures(in reports: [Swift.String]) -> [Rule.Sweep.XUnit.Failure] {
            var failures: [Failure] = []
            for report in reports {
                var current: (suite: Swift.String, name: Swift.String)?
                elements(in: report) { element, after in
                    if element.hasPrefix("<testcase") {
                        current = (plain(attribute("classname", in: element)), plain(attribute("name", in: element)))
                    } else if element.hasPrefix("<failure") || element.hasPrefix("<error"), let failed = current {
                        var message = plain(attribute("message", in: element))
                        if message.isEmpty { message = plain(after[..<(after.firstIndex(of: "<") ?? after.endIndex)]) }
                        failures.append(.init(suite: failed.suite, name: failed.name, message: message))
                        current = nil
                    }
                }
            }
            return failures
        }

        static func plain(_ text: Swift.Substring) -> Swift.String {
            var plain = Swift.String(text)
            for (reference, character) in [("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&apos;", "'"), ("&#10;", " "), ("&amp;", "&")] {
                plain = plain.replacing(reference, with: character)
            }
            return plain.split(whereSeparator: \.isNewline).joined(separator: " ")
        }
    }
#endif
