#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {

        public static var `libc import in composition`: Self {
            .`libc import in composition`(composition: true, package: "swift-package")
        }

        public static func `libc import in composition`(composition: Bool, package: String) -> Self {
            let root = "/workspace/\(package)"
            let examples: [Example]
            if composition {
                examples = [
                    .breach(
                        "darwin",
                        at: Lint.Place("\(root)/Sources/Kernel File/Kernel.Copy.Error+posixErrno.swift"),
                        count: 2,
                        "#if canImport(Darwin)\ninternal import Darwin\n#elseif canImport(Glibc)\ninternal import Glibc\n#endif"
                    ),
                    .breach("submodule", at: Lint.Place("\(root)/Sources/Sockets/Socket.swift"), "import WinSDK.WinSock2"),
                    .passes(
                        "kernel surface",
                        at: Lint.Place("\(root)/Sources/Kernel File/Kernel.Copy.swift"),
                        "public import Kernel\nimport ISO_9945"
                    ),
                    .outside("shim target", at: Lint.Place("\(root)/Sources/Process Shims/Shim.swift"), "internal import Musl"),
                    .breach("shim near miss", at: Lint.Place("\(root)/Sources/Process/Shims.swift"), "internal import Musl"),
                    .outside("tests", at: Lint.Place("\(root)/Tests/Kernel Tests/Fixture.swift"), "import Darwin"),
                    .outside("bare filename", at: "Kernel.swift", "import Darwin"),
                ]
            } else {
                examples = [
                    .outside("outside compositions", at: Lint.Place("\(root)/Sources/Kernel/Kernel.swift"), "internal import Darwin")
                ]
            }
            return Self(
                "libc import in composition",
                statement: "Only a `… Shims` target of a compositions package imports the C library directly.",
                reason: "The C library is the standards packages' surface.",
                basis: .judgement("PLAT-ARCH-009"),
                fix: nil,
                cases: [
                    .init(
                        "direct import",
                        "a compositions package imports the C library `‹module›` directly. The C library is the standards packages' "
                            + "surface: the constant or call this file needs belongs in the standards package that encodes it (errno codes "
                            + "in `swift-iso-9945`'s `Error.Code`, Darwin calls in `swift-darwin-standard`), reached through the platform "
                            + "package. Only a `… Shims` target may import it here."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "each import of `Glibc`, `Darwin`, `Musl`, `WinSDK` or `ucrt` under Sources/ in a repository of compositions; "
                        + "`… Shims` targets are passed over",
                    repair: .cheap
                ),
                examples: examples
            )
        }
    }
#endif
