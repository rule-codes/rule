#if Command
    internal import Byte
    package import NIST_FIPS_180_4
    internal import Rule
    import SwiftSyntax

    extension Rule.Required {
        package struct Body: Hashable, Sendable {
            package let tokens: Swift.String

            init?(_ block: CodeBlockSyntax) {
                let written = Swift.Array(block.statements.tokens(viewMode: .sourceAccurate))
                let kept = written.indices.filter { index in
                    guard written[index].tokenKind == .comma, index + 1 < written.endIndex else { return true }
                    return ![.rightParen, .rightSquare].contains(written[index + 1].tokenKind)
                }
                tokens = kept.map { written[$0].text }.joined(separator: " ")
                guard tokens.count >= Self.least else { return nil }
            }
        }
    }

    extension Rule.Required.Body {
        package var digest: NIST.FIPS.`180-4`.Digest { NIST.FIPS.`180-4`.SHA256.digest(tokens.utf8.map(Byte.init(_:))) }
    }

    extension Rule.Required.Body {

        package static let least = 40
    }
#endif
