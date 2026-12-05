import Byte
import FIPS_180_4
public import Rule_Model
public import Rule_Source_Policy
internal import Rule_Source_Profile
import Source_Profile

extension Rule.Source.Application {
    /// What a measurement with `preparation` of a package in `bundle`
    /// depends on besides the package's own files, as one SHA-256 digest:
    /// the policy revision, the digests of the three tools, and the rules
    /// of the bundle's linter profile. Two measurements of the same commit
    /// with the same measurer give the same counts, wherever the checkout is.
    public static func measurer(
        of preparation: Rule.Source.Preparation,
        bundle: Rule.Source.Bundle
    ) -> Swift.String {
        let policy = Rule.Source.Policy.current
        let rules = Rule.Source.Profile(policy: policy).rules(for: bundle)
        let text = [
            preparation.policyRevision,
            preparation.swiftFormatTool.hex,
            preparation.swiftLintTool.hex,
            preparation.linterTool.hex,
            bundle.rawValue,
            policy.linter(bundle: bundle, rules: rules).digest.hex,
        ].joined(separator: "\u{0}")
        return NIST.FIPS.`180`.`4`.SHA256.digest(Swift.Array(text.utf8).map(Byte.init(_:))).hex
    }
}
