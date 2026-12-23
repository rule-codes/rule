#if Command
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Database {
        @Suite struct Test {
            @Test
            func `the server trusts every connection without a password, and takes one when it is set`() {
                let open = Rule.Application.Sweep.Database.docker(image: "postgres:18", tls: "", hasPassword: false)
                #expect(open.last == "postgres:18")
                #expect(open.contains("POSTGRES_HOST_AUTH_METHOD=trust"))
                #expect(!open.contains("POSTGRES_PASSWORD"))
                let closed = Rule.Application.Sweep.Database.docker(image: "postgres:18", tls: "", hasPassword: true)
                #expect(closed.contains("POSTGRES_PASSWORD"))
                #expect(!closed.contains("POSTGRES_HOST_AUTH_METHOD=trust"))
            }

            @Test
            func `with TLS the server reads the key and the certificate made in the folder`() {
                let command = Rule.Application.Sweep.Database.docker(image: "postgres:18", tls: "/t", hasPassword: false)
                #expect(command.contains("/t:/tls:ro"))
                #expect(command.suffix(7) == ["postgres:18", "-c", "ssl=on", "-c", "ssl_cert_file=/tls/server.crt", "-c", "ssl_key_file=/tls/server.key"])
                #expect(Rule.Application.Sweep.Database.certificate(in: "/t").allSatisfy { $0.contains("/t/server.key") })
            }
        }
    }
#endif
