import Rule
import Testing

@Suite struct `Rule.Repository.Name Tests` {
    @Test func `a name is lowercase words joined by hyphens`() {
        #expect(["socket", "ietf-rfc-3986", "w3c-webauthn"].allSatisfy(Rule.Repository.Name.isFormed))
        #expect(!["", "Socket", "a--b", "-a", "a-", "a b", "a_b", "a.b"].contains(where: Rule.Repository.Name.isFormed))
    }

    @Test func `a name's last word in the plural is found`() {
        #expect(Rule.Repository.Name.plural("sockets") == "sockets")
        #expect(Rule.Repository.Name.plural("standard-library-extensions") == nil)
        #expect(["tls", "windows", "acoustics-analysis", "socket"].allSatisfy { Rule.Repository.Name.plural($0) == nil })
    }

    @Test func `a programming language in a name is found`() {
        #expect(Rule.Repository.Name.language("swift-socket") == "swift")
        #expect(Rule.Repository.Name.language("socket") == nil)
    }
}
