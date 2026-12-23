#if Command
    package import Rule

    extension Rule.Index {
        struct Bitstream {
            let bytes: [Swift.UInt8]
            var position = 32
            var shared: [Swift.UInt64: [[Operand]]] = [:]
            var entries: [Entry] = []

            init(_ bytes: [Swift.UInt8]) {
                self.bytes = bytes
            }
        }
    }

    extension Rule.Index.Bitstream {
        mutating func read() throws(Rule.Index.Error) {
            try read(block: .max, width: 2, end: bytes.count * 8, operands: [])
        }

        private mutating func read(
            block: Swift.UInt64,
            width: Swift.Int,
            end: Swift.Int,
            operands inherited: [[Operand]]
        ) throws(Rule.Index.Error) {
            var abbreviations = inherited
            var described: Swift.UInt64?
            while position + width <= end {
                let code = try fixed(width)
                switch code {
                case 0:
                    try align()
                    return

                case 1:
                    let inner = try variable(8)
                    let width = Swift.Int(clamping: try variable(4))
                    try align()
                    let words = Swift.Int(try fixed(32))
                    guard width >= 2, width <= 32, position + words * 32 <= end else { throw .malformed }
                    try read(block: inner, width: width, end: position + words * 32, operands: shared[inner] ?? [])

                case 2:
                    let operands = try abbreviation()
                    if block == 0 {
                        guard let described else { throw .malformed }
                        shared[described, default: []].append(operands)
                    } else {
                        abbreviations.append(operands)
                    }

                case 3:
                    let code = try variable(6)
                    let count = try variable(6)
                    var values: [Swift.UInt64] = []
                    for _ in 0..<(try bounded(count)) { values.append(try variable(6)) }
                    if block == 0 {
                        if code == 1 { described = values.first }
                    } else {
                        entries.append(.init(block: block, code: code, values: values, blob: []))
                    }

                default:
                    guard code - 4 < Swift.UInt64(abbreviations.count) else { throw .malformed }
                    entries.append(try entry(in: block, as: abbreviations[Swift.Int(code) - 4]))
                }
            }
        }

        private mutating func entry(in block: Swift.UInt64, as operands: [Operand]) throws(Rule.Index.Error) -> Rule.Index.Entry {
            var values: [Swift.UInt64] = []
            var blob: Swift.ArraySlice<Swift.UInt8> = []
            var index = 0
            while index < operands.count {
                switch operands[index] {
                case .array:
                    index += 1
                    guard index < operands.count else { throw .malformed }
                    for _ in 0..<(try bounded(try variable(6))) { values.append(try scalar(operands[index])) }

                case .blob:
                    let count = try bounded(try variable(6))
                    try align()
                    let start = position / 8
                    guard count <= bytes.count - start else { throw .malformed }
                    blob = bytes[start..<(start + count)]
                    position += count * 8
                    try align()

                case .literal, .fixed, .variable:
                    values.append(try scalar(operands[index]))
                }
                index += 1
            }
            guard let code = values.first else { throw .malformed }
            return .init(block: block, code: code, values: Swift.Array(values.dropFirst()), blob: blob)
        }

        private mutating func abbreviation() throws(Rule.Index.Error) -> [Operand] {
            var operands: [Operand] = []
            for _ in 0..<(try bounded(try variable(5))) {
                if try fixed(1) == 1 {
                    operands.append(.literal(try variable(8)))
                    continue
                }
                switch try fixed(3) {
                case 1: operands.append(.fixed(Swift.Int(clamping: try variable(5))))
                case 2: operands.append(.variable(Swift.Int(clamping: try variable(5))))
                case 3: operands.append(.array)
                case 5: operands.append(.blob)
                default: throw .malformed
                }
            }
            return operands
        }

        private mutating func scalar(_ operand: Operand) throws(Rule.Index.Error) -> Swift.UInt64 {
            switch operand {
            case .literal(let value): return value
            case .fixed(let width): return try fixed(width)
            case .variable(let width): return width == 0 ? 0 : try variable(width)
            case .array, .blob: throw .malformed
            }
        }

        private func bounded(_ count: Swift.UInt64) throws(Rule.Index.Error) -> Swift.Int {
            guard count <= Swift.UInt64(bytes.count * 8) else { throw .malformed }
            return Swift.Int(count)
        }

        private mutating func align() throws(Rule.Index.Error) {
            position = (position + 31) & ~31
            guard position <= bytes.count * 8 else { throw .malformed }
        }

        private mutating func fixed(_ width: Swift.Int) throws(Rule.Index.Error) -> Swift.UInt64 {
            guard width >= 0, width <= 64, position + width <= bytes.count * 8 else { throw .malformed }
            var value: Swift.UInt64 = 0
            var taken = 0
            while taken < width {
                let offset = position & 7
                let count = Swift.min(8 - offset, width - taken)
                let bits = (Swift.UInt64(bytes[position >> 3]) >> Swift.UInt64(offset)) & ((1 << Swift.UInt64(count)) - 1)
                value |= bits << Swift.UInt64(taken)
                taken += count
                position += count
            }
            return value
        }

        private mutating func variable(_ width: Swift.Int) throws(Rule.Index.Error) -> Swift.UInt64 {
            guard width >= 2 else { throw .malformed }
            let more: Swift.UInt64 = 1 << Swift.UInt64(width - 1)
            var value: Swift.UInt64 = 0
            var shift: Swift.UInt64 = 0
            while true {
                let chunk = try fixed(width)
                value |= (chunk & (more - 1)) << shift
                guard chunk & more != 0 else { return value }
                shift += Swift.UInt64(width - 1)
                guard shift < 64 else { throw .malformed }
            }
        }
    }
#endif
