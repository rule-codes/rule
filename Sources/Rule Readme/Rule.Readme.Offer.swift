#if Command
    package import ISO_4217
    import JSON
    import Product_Macro
    package import Rule

    extension Rule.Readme {
        @Memberwise
        package struct Offer: Sendable, Hashable {
            package let currency: ISO.`4217`.Code
            package let yearly: [Swift.Int]
        }
    }

    extension Rule.Readme.Offer {
        package static let location: Swift.String = "https://rule.codes/licence.json"

        package init(json text: Swift.String) throws(Rule.Error) {
            let document: JSON
            do throws(JSON.Error) {
                document = try JSON.parse(text)
            } catch {
                throw .configuration("the published offer is not JSON: \(error)")
            }
            guard let currency = Swift.String(document["currency"] as JSON?), let tiers = document["tiers"].array else {
                throw .configuration("the published offer holds no currency and tiers array")
            }
            let code: ISO.`4217`.Code
            do throws(ISO.`4217`.Code.Error) {
                code = try .init(currency)
            } catch {
                throw .configuration("the published offer names no currency: \(error)")
            }
            self.init(currency: code, yearly: tiers.compactMap { Swift.Int($0["yearly"]) })
        }

        package var least: Swift.Int? { yearly.min() }

        package var price: Swift.String? {
            guard let least else { return nil }
            var digits = ""
            for (offset, digit) in Swift.String(least).reversed().enumerated() {
                if offset > 0, offset % 3 == 0 { digits.append(",") }
                digits.append(digit)
            }
            return (currency.value == "EUR" ? "€" : currency.value + " ") + Swift.String(digits.reversed())
        }
    }
#endif
