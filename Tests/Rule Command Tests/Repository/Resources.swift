#if Command
    import Byte
    import Foundation

    enum Resources {
        static func url(forResource name: String, withExtension ext: String) -> URL? {
            Bundle.module.url(forResource: name, withExtension: ext)
        }

        static func decode<T: Decodable>(_ type: T.Type, contentsOf url: URL) throws(Fault) -> T {
            do {
                return try JSONDecoder().decode(type, from: Data(contentsOf: url))
            } catch {
                throw Fault(error)
            }
        }

        static func bytes(contentsOf url: URL) throws(Fault) -> [Byte] {
            do {
                return try Data(contentsOf: url).map { Byte(bitPattern: $0) }
            } catch {
                throw Fault(error)
            }
        }

        static func jsonObject<Bytes: Swift.Sequence>(with bytes: Bytes) throws(Fault) -> Any where Bytes.Element == UInt8 {
            do {
                return try JSONSerialization.jsonObject(with: Data(bytes))
            } catch {
                throw Fault(error)
            }
        }

        static func data(withJSONObject object: [String: Any]) throws(Fault) -> [Byte] {
            do {
                return try JSONSerialization.data(withJSONObject: object).map { Byte(bitPattern: $0) }
            } catch {
                throw Fault(error)
            }
        }

        static func substitute(of target: String, with replacement: String, in text: String) -> String {
            text.replacingOccurrences(of: target, with: replacement)
        }
    }
#endif
