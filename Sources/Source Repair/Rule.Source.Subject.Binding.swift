extension Rule.Source.Subject {
    package struct Binding: Hashable, Sendable {
        package let identity: Swift.String
        package let digest: NIST.FIPS.`180`.`4`.Digest

        package init(identity: Swift.String, digest: NIST.FIPS.`180`.`4`.Digest) {
            self.identity = identity
            self.digest = digest
        }
    }
}

extension Rule.Source.Subject.Binding: JSON.Coded {

    package static var coder: Coder { Coder() }
}
