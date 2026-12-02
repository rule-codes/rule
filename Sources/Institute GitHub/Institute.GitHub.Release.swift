public import Institute_Model
import JSON

import struct Swift.String

extension Institute.GitHub {
    /// One JSON object read through the `gh api` transport, and the
    /// errors of that read.
    public enum Release {}
}

extension Institute.GitHub.Release {
    static func object(_ path: Swift.String) throws(Error) -> JSON {
        let response: Institute.GitHub.Transport.Response
        do throws(Institute.GitHub.Transport.Error) {
            response = try Institute.GitHub.Transport.request(method: "GET", path: path)
        } catch {
            throw .transport(error)
        }
        guard response.status == 200 else {
            throw .status(path: path, status: response.status)
        }
        do throws(JSON.Error) {
            return try JSON.parse(response.body)
        } catch {
            throw .malformed("\(path) is not JSON: \(error)")
        }
    }
}
