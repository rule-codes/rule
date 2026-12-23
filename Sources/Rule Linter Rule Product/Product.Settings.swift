#if Command
    internal import SwiftSyntax

    extension Product {
        internal struct Settings {
            var features: Swift::Set<Swift::String> = []
            var mainActor = false
        }
    }

    extension Product.Settings {
        init(_ node: some SyntaxProtocol) {
            for call in node.tokens(viewMode: .sourceAccurate)
            where call.tokenKind == .identifier("enableUpcomingFeature")
                || call.tokenKind == .identifier("enableExperimentalFeature")
            {
                guard let parent = call.parent?.parent?.parent?.as(FunctionCallExprSyntax.self),
                    let feature = parent.arguments.first?.expression.as(StringLiteralExprSyntax.self)
                else { continue }
                features.insert(feature.segments.trimmedDescription)
            }
            mainActor = node.trimmedDescription.contains("defaultIsolation(MainActor.self)")
        }
    }
#endif
