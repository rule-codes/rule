// swift-tools-version: 6.4

import PackageDescription

let socket: TargetDependencyCondition? = .when(
    platforms: [.macOS, .macCatalyst, .iOS, .tvOS, .watchOS, .visionOS, .linux, .android, .openbsd],
    traits: ["Socket"]
)

let package = Package(
    name: "postgresql",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "PostgreSQL Wire", targets: ["PostgreSQL Wire"]),
        .library(name: "PostgreSQL SQL", targets: ["PostgreSQL SQL"]),
        .library(name: "PostgreSQL", targets: ["PostgreSQL"]),
        .library(name: "PostgreSQL Migrations", targets: ["PostgreSQL Migrations"]),
        .library(name: "PostgreSQL Fill", targets: ["PostgreSQL Fill"]),
        .library(name: "PostgreSQL Test Support", targets: ["PostgreSQL Test Support"]),
    ],
    traits: [
        .trait(
            name: "Socket",
            description: "Connection, pools, transactions, notifications and decoding over socket, stream and tls; not on Windows"
        ),
        .trait(name: "Tagged", description: "PostgreSQL conformances for Tagged"),
    ],
    dependencies: [
        .package(
            url: "https://github.com/rule-codes/sql",
            branch: "main",
            traits: [.trait(name: "Tagged", condition: .when(traits: ["Tagged"]))]
        ),
        .package(url: "https://github.com/rule-codes/byte", branch: "main"),
        .package(url: "https://github.com/rule-codes/binary", branch: "main", traits: ["Serializer"]),
        .package(url: "https://github.com/rule-codes/iso-9945", branch: "main"),
        .package(url: "https://github.com/rule-codes/microsoft-windows-32", branch: "main"),
        .package(url: "https://github.com/rule-codes/iso-9075-11", branch: "main"),
        .package(url: "https://github.com/rule-codes/iso-9075-2", branch: "main"),
        .package(url: "https://github.com/rule-codes/iso-9075-3", branch: "main", traits: ["Interface"]),
        .package(url: "https://github.com/rule-codes/environment", branch: "main"),
        .package(url: "https://github.com/rule-codes/thread", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-9562", branch: "main"),
        .package(url: "https://github.com/rule-codes/tagged", branch: "main"),
        .package(url: "https://github.com/rule-codes/time", branch: "main"),
        .package(url: "https://github.com/rule-codes/cardinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/difference", branch: "main"),
        .package(url: "https://github.com/rule-codes/json", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-8259", branch: "main"),
        .package(url: "https://github.com/rule-codes/order", branch: "main"),
        .package(url: "https://github.com/rule-codes/async", branch: "main", traits: ["Semaphore"]),
        .package(url: "https://github.com/rule-codes/socket", branch: "main", traits: ["Event", "IPAddress"]),
        .package(url: "https://github.com/rule-codes/stream", branch: "main"),
        .package(url: "https://github.com/rule-codes/ownership", branch: "main"),
        .package(url: "https://github.com/rule-codes/tls", branch: "main"),
        .package(url: "https://github.com/rule-codes/domain-name-system", branch: "main", traits: ["ISO_9945"]),
        .package(url: "https://github.com/rule-codes/ietf-rfc-1035", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-1123", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-9525", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-791", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-3986", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-4013", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-4291", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-7677", branch: "main"),
        .package(url: "https://github.com/rule-codes/ip-address", branch: "main"),
        .package(url: "https://github.com/rule-codes/file-system", branch: "main"),
        .package(url: "https://github.com/rule-codes/linux-kernel", branch: "main"),
        .package(url: "https://github.com/rule-codes/product", branch: "main", traits: ["Macro"]),
    ],
    targets: [
        // PostgreSQL's frontend/backend protocol: its messages, the framing of a byte stream, the start-up and query
        // flows as state machines, and the formats of the values the driver binds and reads. It does no I/O.
        .target(
            name: "PostgreSQL Wire",
            dependencies: [
                .product(name: "Byte", package: "byte"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Binary", package: "binary"),
                .product(name: "ISO 9075-2", package: "iso-9075-2"),
                .product(name: "IETF RFC 9562", package: "ietf-rfc-9562"),
                .product(name: "Time", package: "time"),
                .product(name: "Product Macro", package: "product"),
            ]
        ),
        // PostgreSQL's dialect as statements and expressions: placeholders, data types, arrays, JSONB, text search,
        // windows, aggregates, triggers and notifications. It runs nothing and names no engine.
        .target(
            name: "PostgreSQL SQL",
            dependencies: [
                .target(name: "PostgreSQL Wire"),
                .product(name: "SQL", package: "sql"),
                .product(name: "ISO 9075-2", package: "iso-9075-2"),
                .product(name: "ISO 9075-3", package: "iso-9075-3"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Time", package: "time"),
                .product(name: "IETF RFC 9562", package: "ietf-rfc-9562"),
                .product(name: "Tagged", package: "tagged"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Difference", package: "difference"),
                .product(name: "JSON", package: "json"),
                .product(name: "JSON Standard Library Integration", package: "json"),
                .product(name: "IETF RFC 8259", package: "ietf-rfc-8259"),
                .product(name: "Order", package: "order"),
            ]
        ),
        // The database: configuration, connections, transactions, notifications and errors, over socket, stream and
        // tls as a private engine under the Socket trait.
        .target(
            name: "PostgreSQL",
            dependencies: [
                .target(name: "PostgreSQL Wire"),
                .target(name: "PostgreSQL SQL"),
                .product(name: "SQL", package: "sql"),
                .product(name: "ISO 9075-2", package: "iso-9075-2"),
                .product(name: "ISO 9075-3", package: "iso-9075-3"),
                .product(name: "ISO 9075-11", package: "iso-9075-11"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Thread", package: "thread", condition: socket),
                .product(name: "Environment", package: "environment"),
                .product(
                    name: "ISO 9945 Kernel Identity",
                    package: "iso-9945",
                    condition: .when(platforms: [.macOS, .macCatalyst, .iOS, .tvOS, .watchOS, .visionOS, .linux, .android, .openbsd])
                ),
                .product(
                    name: "Microsoft Windows 32 Identity",
                    package: "microsoft-windows-32",
                    condition: .when(platforms: [.windows])
                ),
                .product(name: "Async Lifecycle", package: "async", condition: socket),
                .product(name: "Socket", package: "socket", condition: socket),
                .product(name: "Socket Event", package: "socket", condition: socket),
                .product(name: "Socket IP Address", package: "socket", condition: socket),
                .product(name: "IETF RFC 3986", package: "ietf-rfc-3986"),
                .product(name: "IETF RFC 4013", package: "ietf-rfc-4013", condition: socket),
                .product(name: "Stream", package: "stream", condition: socket),
                .product(name: "Ownership", package: "ownership", condition: socket),
                .product(name: "TLS", package: "tls", condition: socket),
                .product(name: "Domain Name System", package: "domain-name-system", condition: socket),
                .product(name: "Domain Name System ISO 9945", package: "domain-name-system", condition: socket),
                .product(name: "IETF RFC 1035", package: "ietf-rfc-1035", condition: socket),
                .product(name: "IETF RFC 1123", package: "ietf-rfc-1123", condition: socket),
                .product(name: "IETF RFC 9525", package: "ietf-rfc-9525", condition: socket),
                .product(name: "IETF RFC 791", package: "ietf-rfc-791", condition: socket),
                .product(name: "IETF RFC 4291", package: "ietf-rfc-4291", condition: socket),
                .product(name: "IETF RFC 7677", package: "ietf-rfc-7677", condition: socket),
                .product(name: "IP Address", package: "ip-address", condition: socket),
                .product(name: "File System", package: "file-system"),
                .product(name: "Product Macro", package: "product"),
            ]
        ),
        // Several sets of migrations in one database, each in a schema of its own.
        .target(
            name: "PostgreSQL Migrations",
            dependencies: [
                .target(name: "PostgreSQL"),
                .target(name: "PostgreSQL SQL"),
                .product(name: "SQL", package: "sql", condition: .when(traits: ["Socket"])),
                .product(name: "SQL Migrations", package: "sql", condition: .when(traits: ["Socket"])),
                .product(name: "ISO 9075-2", package: "iso-9075-2", condition: .when(traits: ["Socket"])),
                .product(name: "ISO 9075-3", package: "iso-9075-3", condition: .when(traits: ["Socket"])),
                .product(name: "Cardinal", package: "cardinal", condition: .when(traits: ["Socket"])),
            ]
        ),
        // Fills a migrated database to a size, and measures how the allocations of a server's requests grow from that
        // size to twice it (the measurement is Linux only). Under Socket.
        .target(
            name: "PostgreSQL Fill",
            dependencies: [
                .target(name: "PostgreSQL"),
                .target(name: "PostgreSQL SQL"),
                .product(name: "SQL", package: "sql", condition: .when(traits: ["Socket"])),
                .product(name: "SQL Migrations", package: "sql", condition: .when(traits: ["Socket"])),
                .product(name: "ISO 9075-2", package: "iso-9075-2", condition: .when(traits: ["Socket"])),
                .product(name: "ISO 9075-3", package: "iso-9075-3", condition: .when(traits: ["Socket"])),
                .product(name: "Cardinal", package: "cardinal", condition: .when(traits: ["Socket"])),
                .product(name: "JSON", package: "json", condition: .when(traits: ["Socket"])),
                .product(name: "Linux Kernel Memory Standard", package: "linux-kernel", condition: .when(platforms: [.linux], traits: ["Socket"])),
            ]
        ),
        // A proxy between a database and its server that makes the connection go silent each way it can, for the
        // fault checks. No product; only under Socket.
        .target(
            name: "PostgreSQL Proxy",
            dependencies: [
                .target(name: "PostgreSQL"),
                .target(name: "PostgreSQL SQL"),
                .product(name: "Byte", package: "byte", condition: .when(platforms: [.macOS, .macCatalyst, .iOS, .tvOS, .watchOS, .visionOS, .linux, .android, .openbsd], traits: ["Socket"])),
                .product(name: "Stream", package: "stream", condition: .when(platforms: [.macOS, .macCatalyst, .iOS, .tvOS, .watchOS, .visionOS, .linux, .android, .openbsd], traits: ["Socket"])),
                .product(
                    name: "Ownership",
                    package: "ownership",
                    condition: .when(platforms: [.macOS, .macCatalyst, .iOS, .tvOS, .watchOS, .visionOS, .linux, .android, .openbsd], traits: ["Socket"])
                ),
                .product(name: "Socket", package: "socket", condition: .when(platforms: [.macOS, .macCatalyst, .iOS, .tvOS, .watchOS, .visionOS, .linux, .android, .openbsd], traits: ["Socket"])),
                .product(
                    name: "Socket Event",
                    package: "socket",
                    condition: .when(platforms: [.macOS, .macCatalyst, .iOS, .tvOS, .watchOS, .visionOS, .linux, .android, .openbsd], traits: ["Socket"])
                ),
                .product(
                    name: "Socket IP Address",
                    package: "socket",
                    condition: .when(platforms: [.macOS, .macCatalyst, .iOS, .tvOS, .watchOS, .visionOS, .linux, .android, .openbsd], traits: ["Socket"])
                ),
                .product(
                    name: "IP Address",
                    package: "ip-address",
                    condition: .when(platforms: [.macOS, .macCatalyst, .iOS, .tvOS, .watchOS, .visionOS, .linux, .android, .openbsd], traits: ["Socket"])
                ),
                .product(
                    name: "Domain Name System",
                    package: "domain-name-system",
                    condition: .when(platforms: [.macOS, .macCatalyst, .iOS, .tvOS, .watchOS, .visionOS, .linux, .android, .openbsd], traits: ["Socket"])
                ),
                .product(
                    name: "Domain Name System ISO 9945",
                    package: "domain-name-system",
                    condition: .when(platforms: [.macOS, .macCatalyst, .iOS, .tvOS, .watchOS, .visionOS, .linux, .android, .openbsd], traits: ["Socket"])
                ),
                .product(
                    name: "IETF RFC 1035",
                    package: "ietf-rfc-1035",
                    condition: .when(platforms: [.macOS, .macCatalyst, .iOS, .tvOS, .watchOS, .visionOS, .linux, .android, .openbsd], traits: ["Socket"])
                ),
                .product(
                    name: "IETF RFC 3986",
                    package: "ietf-rfc-3986",
                    condition: .when(platforms: [.macOS, .macCatalyst, .iOS, .tvOS, .watchOS, .visionOS, .linux, .android, .openbsd], traits: ["Socket"])
                ),
            ]
        ),
        // The scratch databases a test run makes: their names, which of them a run that no longer exists left
        // behind, and how many are open at once. No product; only under Socket.
        .target(
            name: "PostgreSQL Scratch",
            dependencies: [
                .target(name: "PostgreSQL SQL"),
                .product(
                    name: "ISO 9075-2",
                    package: "iso-9075-2",
                    condition: .when(platforms: [.macOS, .macCatalyst, .iOS, .tvOS, .watchOS, .visionOS, .linux, .android, .openbsd], traits: ["Socket"])
                ),
                .product(
                    name: "ISO 9945 Kernel Process",
                    package: "iso-9945",
                    condition: .when(platforms: [.macOS, .macCatalyst, .iOS, .tvOS, .watchOS, .visionOS, .linux, .android, .openbsd], traits: ["Socket"])
                ),
                .product(
                    name: "ISO 9945 Kernel System",
                    package: "iso-9945",
                    condition: .when(platforms: [.macOS, .macCatalyst, .iOS, .tvOS, .watchOS, .visionOS, .linux, .android, .openbsd], traits: ["Socket"])
                ),
                .product(
                    name: "Async Semaphore",
                    package: "async",
                    condition: .when(platforms: [.macOS, .macCatalyst, .iOS, .tvOS, .watchOS, .visionOS, .linux, .android, .openbsd], traits: ["Socket"])
                ),
                .product(name: "Cardinal", package: "cardinal", condition: .when(platforms: [.macOS, .macCatalyst, .iOS, .tvOS, .watchOS, .visionOS, .linux, .android, .openbsd], traits: ["Socket"])),
            ]
        ),
        .target(
            name: "PostgreSQL Test Support",
            dependencies: [
                .target(name: "PostgreSQL"),
                .target(name: "PostgreSQL SQL"),
                .target(name: "PostgreSQL Proxy"),
                .target(name: "PostgreSQL Scratch"),
            ]
        ),
        .testTarget(
            name: "PostgreSQL Wire Tests",
            dependencies: [
                .target(name: "PostgreSQL Wire"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Binary", package: "binary"),
                .product(name: "ISO 9075-2", package: "iso-9075-2"),
                .product(name: "IETF RFC 9562", package: "ietf-rfc-9562"),
                .product(name: "Time", package: "time"),
            ]
        ),
        .testTarget(
            name: "PostgreSQL Tests",
            dependencies: [
                .target(name: "PostgreSQL Wire"),
                .target(name: "PostgreSQL SQL"),
                .target(name: "PostgreSQL"),
                .target(name: "PostgreSQL Migrations"),
                .target(name: "PostgreSQL Fill"),
                .target(name: "PostgreSQL Proxy"),
                .target(name: "PostgreSQL Scratch"),
                .target(name: "PostgreSQL Test Support"),
                .product(name: "SQL", package: "sql"),
                .product(name: "SQL Test Support", package: "sql"),
                .product(name: "SQL Macros", package: "sql"),
                .product(name: "ISO 9945 Kernel Process", package: "iso-9945", condition: socket),
                .product(name: "Stream", package: "stream", condition: socket),
                .product(name: "Socket", package: "socket", condition: socket),
                .product(name: "Socket Event", package: "socket", condition: socket),
                .product(name: "Ownership", package: "ownership", condition: socket),
                .product(name: "Tagged", package: "tagged"),
                .product(name: "SQL Migrations", package: "sql"),
                .product(name: "ISO 9075-2", package: "iso-9075-2"),
                .product(name: "ISO 9075-3", package: "iso-9075-3"),
                .product(name: "ISO 9075-11", package: "iso-9075-11"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Time", package: "time"),
                .product(name: "IETF RFC 9562", package: "ietf-rfc-9562"),
                .product(name: "IETF RFC 3986", package: "ietf-rfc-3986"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Difference", package: "difference"),
                .product(name: "IETF RFC 4013", package: "ietf-rfc-4013", condition: socket),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
