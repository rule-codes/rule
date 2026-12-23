#if Command
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Claim {
        @Suite struct Test {
            @Test
            func `a time is read from ISO 8601 and from an HTTP Date header, and written back`() {
                #expect(Rule.Application.Sweep.Claim.seconds("1970-01-01T00:00:00Z") == 0)
                #expect(Rule.Application.Sweep.Claim.seconds("2026-12-20T08:34:00Z\n") == 1_797_755_640)
                #expect(Rule.Application.Sweep.Claim.seconds("no time") == nil)
                #expect(Rule.Application.Sweep.Claim.date(headers: "HTTP/2.0 200 OK\nDate: Sun, 20 Dec 2026 08:34:00 GMT\nEtag: x") == 1_797_755_640)
                #expect(Rule.Application.Sweep.Claim.date(headers: "HTTP/2.0 200 OK") == nil)
                #expect(Rule.Application.Sweep.Claim.text(1_797_755_640) == "2026-12-20T08:34:00Z")
            }

            @Test
            func `a whole sweep waits only for another platform's start less than an hour ago`() {
                let now = 1_797_755_640
                let starts: [(platform: Swift.String, at: Swift.String)] = [
                    ("linux", "2026-12-20T08:00:00Z\n"),
                    ("android", "2026-12-20T07:00:00Z\n"),
                    ("wasm", "unreadable"),
                ]
                #expect(Rule.Application.Sweep.Claim.waits(for: "linux", kind: "linux", starts: starts, now: now) == nil)
                #expect(Rule.Application.Sweep.Claim.waits(for: "android", kind: "linux", starts: starts, now: now)?.contains("The whole linux sweep") == true)
                #expect(Rule.Application.Sweep.Claim.waits(for: "android", kind: "linux", starts: starts, now: now + 3_600) == nil)
            }

            @Test
            func `gh's answer splits into headers and body at the first blank line`() {
                let parts = Rule.Application.Sweep.Claim.split("HTTP/2.0 404 Not Found\r\nDate: x\r\n\r\n{\"message\":\"Not Found\"}")
                #expect(parts.headers == "HTTP/2.0 404 Not Found\nDate: x")
                #expect(parts.body == "{\"message\":\"Not Found\"}")
            }
        }
    }
#endif
