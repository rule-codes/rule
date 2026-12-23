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
                #expect(Rule.Application.Fork.Grew.rows(placement) == [.init(repository: "f/a", matches: "1.0.0", latest: "1.1.0")])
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
                let row = Rule.Application.Fork.Grew.Row(repository: "f/a", matches: "1.0.0", latest: "1.1.0")
                let body = Rule.Application.Fork.Issues.body(row, gaps: new, run: "R")
                #expect(body.contains("- missing `M.a`: func a()\n- spi `M.b` (SPI G): func b()\n"))
                #expect(body.hasSuffix("Found by the census workflow, run R.\n"))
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
