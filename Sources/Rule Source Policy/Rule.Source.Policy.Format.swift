package import Rule

extension Rule.Source.Policy {
    package struct Format: Sendable {
        package let document: Document
        package let repair: Document

        package init(document: Document, repair: Document) {
            self.document = document
            self.repair = repair
        }
    }
}
