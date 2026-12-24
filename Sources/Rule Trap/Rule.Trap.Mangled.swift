#if Command
    internal import Rule

    extension Rule.Trap {
        struct Mangled {
            private var rest: Swift.Substring
            private var head = Head.none
            private var generics = 0
            private var open: [(generics: Swift.Int, standard: Swift.Bool)] = []
        }
    }

    extension Rule.Trap.Mangled {
        private enum Head {
            case none
            case module
            case named
            case standard
        }

        static func holdsGeneric(_ type: Swift.String) -> Swift.Bool {
            guard type.hasPrefix("$s") else { return false }
            var name = Self(rest: type.dropFirst(2))
            while !name.rest.isEmpty { name.step() }
            return name.generics > 0
        }

        private mutating func step() {
            guard let next = rest.first else { return }
            if next.isNumber {
                identifier()
                head = head == .module ? .named : .none
                return
            }
            rest = rest.dropFirst()
            switch next {
            case "x": generics += 1

            case "q":
                generics += 1
                if rest.first == "d" {
                    rest = rest.dropFirst()
                    number()
                }
                number()

            case "Q":
                let member = rest.first
                rest = rest.dropFirst()
                if member == "z" || member == "Z" || member == "y" || member == "Y" { generics += 1 }
                if member == "y" || member == "Y" { number() }

            case "s": head = .module

            case "S":
                rest = rest.drop { $0.isNumber }
                head = rest.first.map { "_PpRr".contains($0) } ?? true ? .none : .standard
                rest = rest.dropFirst(rest.first == "c" ? 2 : 1)

            case "A":
                rest = rest.drop { $0.isNumber || $0.isLowercase }.dropFirst()
                head = .none

            case "X", "Y": rest = rest.dropFirst()
            case "V", "O": head = head == .named ? .standard : .none
            case "C": head = .none
            case "y": open.append((generics, head == .standard))

            case "G":
                if let outer = open.popLast(), !outer.standard { generics = outer.generics }

            default: break
            }
        }

        private mutating func number() {
            rest = rest.drop { $0.isNumber }
            if rest.first == "_" { rest = rest.dropFirst() }
        }

        private mutating func identifier() {
            var substitutes = rest.first == "0"
            if substitutes { rest = rest.dropFirst() }
            repeat {
                while substitutes, let letter = rest.first, letter.isLetter {
                    substitutes = letter.isLowercase
                    rest = rest.dropFirst()
                }
                if rest.first == "0" {
                    rest = rest.dropFirst()
                    return
                }
                let digits = rest.prefix { $0.isNumber }
                rest = rest.dropFirst(digits.count)
                guard let length = Swift.Int(digits) else { return }
                rest = rest.dropFirst(length)
            } while substitutes
        }
    }
#endif
