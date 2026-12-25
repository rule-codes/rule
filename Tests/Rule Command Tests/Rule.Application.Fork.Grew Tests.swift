#if Command
    import JSON
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Fork.Grew {
        @Suite struct Test {
            @Test
            func `versions are ordered as sort -V orders them`() {
                #expect(Rule.Application.Fork.Grew.newer("1.10.0", than: "1.9.2"))
                #expect(Rule.Application.Fork.Grew.newer("v2.0.0", than: "v1.12.0"))
                #expect(!Rule.Application.Fork.Grew.newer("1.2.0", than: "1.2.0"))
                #expect(!Rule.Application.Fork.Grew.newer("1.2.0", than: "1.10.0"))
                #expect(Rule.Application.Fork.Grew.newer("1.2.0.1", than: "1.2.0"))
            }

            @Test
            func `only a fork that is not archived and states its upstream, version and newest tag is a row`() throws {
                let placement = try JSON.parse(
                    #"{"placement":[{"repository":"f/a","class":"fork","upstream":"u/a","matches":"1.0.0","latest":"1.1.0"},"#
                        + #"{"repository":"f/b","class":"fork","archived":true,"upstream":"u/b","matches":"1.0.0","latest":"1.1.0"},"#
                        + #"{"repository":"f/c","class":"fork","upstream":"u/c","matches":"1.0.0","latest":null},"#
                        + #"{"repository":"f/d","class":"library","upstream":"u/d","matches":"1.0.0","latest":"1.1.0"}]}"#
                )
                #expect(Rule.Application.Fork.Grew.rows(placement) == [.init(repository: "f/a", matches: "1.0.0", latest: "1.1.0", upstream: "u/a")])
                let text = Rule.Application.Fork.Grew.text(Rule.Application.Fork.Grew.rows(placement))
                #expect(Rule.Application.Fork.Upstreams.rows(text) == Rule.Application.Fork.Grew.rows(placement))
            }
        }
    }

    extension Rule.Application.Fork.Issues {
        @Suite struct Test {
            @Test
            func `a missing or spi gap that the README does not list is new`() throws {
                let gaps = try [
                    #"{"kind":"missing","listed":false,"module":"M","symbol":"a","group":"","upstreamDeclaration":"func a()"}"#,
                    #"{"kind":"spi","listed":false,"module":"M","symbol":"b","group":"G","upstreamDeclaration":"func b()"}"#,
                    #"{"kind":"missing","listed":true,"module":"M","symbol":"c","group":"","upstreamDeclaration":"func c()"}"#,
                    #"{"kind":"added","listed":false,"module":"M","symbol":"d","group":"","upstreamDeclaration":""}"#,
                ].map { line in try JSON.parse(line) }
                let new = Rule.Application.Fork.Issues.new(gaps)
                #expect(new.count == 2)
                let row = Rule.Application.Fork.Grew.Row(repository: "f/a", matches: "1.0.0", latest: "1.1.0", upstream: "https://github.com/u/a")
                let release = Rule.Application.Fork.Issues.Release(tag: "1.1.0", native: [], advisories: [])
                let body = Rule.Application.Fork.Issues.body(row, release, gaps: new, run: "R")
                #expect(body.contains("- missing `M.a`: func a()\n- spi `M.b` (SPI G): func b()\n"))
                #expect(body.hasSuffix("Found by the census workflow, run R.\n"))
            }

            @Test
            func `each version tag after the matched one gets an issue, also one that only repairs`() {
                let listed = ["1.0.0", "1.0.1", "1.1.0", "v1.0.2", "1.1.0-beta.1", "1.2.0", "nightly"].map { "abc\trefs/tags/\($0)\n" }.joined()
                #expect(Rule.Application.Fork.Issues.Release.tags(listed, after: "1.0.0", to: "1.1.0") == ["1.0.1", "v1.0.2", "1.1.0"])
                #expect(Rule.Application.Fork.Issues.Release.tags("", after: "1.0.0", to: "1.1.0") == ["1.1.0"])
                let row = Rule.Application.Fork.Grew.Row(repository: "f/a", matches: "1.0.0", latest: "1.1.0", upstream: "https://github.com/u/a")
                let plain = Rule.Application.Fork.Issues.Release(tag: "1.0.1", native: [], advisories: [])
                #expect(Rule.Application.Fork.Issues.title(row, plain) == "Upstream 1.0.1 is newer than 1.0.0, which the fork matches")
                let body = Rule.Application.Fork.Issues.body(row, plain, gaps: [], run: "R")
                #expect(body.contains("C sources: unchanged since `1.0.0`."))
                #expect(body.contains("no published advisory"))
                #expect(!body.contains("Public API"))
            }

            @Test
            func `an issue names the advisory its tag repairs, the C sources that changed, and what could not be read`() throws {
                let json = try JSON.parse(
                    #"{"ghsa_id":"GHSA-1","severity":"high","summary":"A bound is not checked","html_url":"https://example.com/1","vulnerabilities":[{"patched_versions":">= 1.0.1, 0.9.8"}]}"#
                )
                let advisory = try #require(Rule.Application.Fork.Issues.Advisory(json))
                #expect(advisory.isRepaired(by: "v1.0.1") && advisory.isRepaired(by: "0.9.8") && !advisory.isRepaired(by: "1.0.10"))
                let native = Rule.Application.Fork.Issues.Release.native(in: "Sources/C/a.c\nSources/C/include/a.h\nSources/A.swift\nx.c/README\n")
                #expect(native == ["Sources/C/a.c", "Sources/C/include/a.h"])
                let row = Rule.Application.Fork.Grew.Row(repository: "f/a", matches: "1.0.0", latest: "1.0.1", upstream: "https://github.com/u/a")
                let release = Rule.Application.Fork.Issues.Release(tag: "1.0.1", native: native, advisories: [advisory])
                #expect(Rule.Application.Fork.Issues.title(row, release) == "Upstream 1.0.1 repairs a security fault, and the fork matches 1.0.0")
                let body = Rule.Application.Fork.Issues.body(row, release, gaps: nil, run: "R")
                #expect(body.contains("- [GHSA-1](https://example.com/1), severity high: A bound is not checked\n"))
                #expect(body.contains("C sources: 2 files"))
                #expect(body.contains("Public API: not compared"))
                let unread = Rule.Application.Fork.Issues.body(row, .init(tag: "1.0.1"), gaps: nil, run: "R")
                #expect(unread.contains("advisories could not be read") && unread.contains("C sources: could not be compared."))
            }

            @Test
            func `a refused issue says what GitHub answered`() {
                let refused = Rule.Application.Fork.Issues.refusal(#"{"message":"Issues has been disabled in this repository.","status":"410"}"#)
                #expect(refused == "; GitHub answered: Issues has been disabled in this repository.")
                #expect(Rule.Application.Fork.Issues.refusal("").isEmpty)
            }

            @Test
            func `an issue whose title names the tag is the issue of that tag`() throws {
                let issues = try JSON.parse(#"[{"title":"Upstream 1.1.0 declares 2 public or SPI declarations the fork lacks"}]"#)
                #expect(Rule.Application.Fork.Issues.known(issues, latest: "1.1.0"))
                #expect(!Rule.Application.Fork.Issues.known(issues, latest: "1.1"))
            }
        }
    }
#endif
