import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

struct API: Sendable {
    let origin: URL
    let token: String?

    static func server(_ address: String) throws -> URL {
        guard var parts = URLComponents(string: address.trimmingCharacters(in: .whitespacesAndNewlines)),
              parts.scheme?.lowercased() == "https", let host = parts.host, !host.isEmpty,
              parts.user == nil, parts.password == nil, parts.query == nil, parts.fragment == nil,
              parts.path.isEmpty || parts.path == "/" else { throw APIError.invalidOrigin }
        parts.scheme = "https"
        parts.host = host.lowercased()
        parts.path = ""
        if parts.port == 443 { parts.port = nil }
        guard let url = parts.url else { throw APIError.invalidOrigin }
        return url
    }

    func login(username: String, password: String) async throws -> Session {
        let body = try JSONEncoder().encode(["username": username, "password": password])
        return try await request("session", method: "POST", body: body)
    }

    func logout() async throws {
        let _: [String: Bool] = try await request("session", method: "DELETE")
    }

    func user() async throws -> User {
        let result: [String: User] = try await request("session")
        guard let user = result["user"] else { throw APIError.invalidResponse }
        return user
    }

    func catalog() async throws -> Catalog { try await request("lists") }

    func board(_ id: Int, edits: [Edit] = []) async throws -> Board {
        let board: Board
        if edits.isEmpty {
            board = try await request("lists/\(id)")
        } else {
            board = try await request("lists/\(id)/sync", method: "POST", body: WireEdit.body(edits))
        }
        guard board.list.id == id else { throw APIError.invalidResponse }
        return board
    }

    func create(_ name: String) async throws -> Int {
        let result: [String: Int] = try await request("lists", method: "POST", body: JSONEncoder().encode(["name": name]))
        guard let id = result["id"] else { throw APIError.invalidResponse }
        return id
    }

    func manage(_ id: Int, kind: String, value: String?) async throws {
        if kind == "delete" {
            let _: [String: Bool] = try await request("lists/\(id)", method: "DELETE")
        } else {
            var action = ["kind": kind]
            action["value"] = value
            let _: [String: Bool] = try await request("lists/\(id)/actions", method: "POST", body: JSONEncoder().encode(action))
        }
    }

    func picture(_ key: String) async throws -> Data? {
        let result: [String: Data] = try await request("pictures/\(key)")
        return result["png"]
    }

    func savePicture(_ pixels: Data?) async throws -> String {
        let body = try pixels.map { try JSONEncoder().encode(["rgba": $0]) }
        let result: [String: String] = try await request("profile/picture", method: body == nil ? "DELETE" : "PUT", body: body)
        guard let key = result["picture"] else { throw APIError.invalidResponse }
        return key
    }

    private static let http = URLSession(configuration: .ephemeral, delegate: RefuseRedirects(), delegateQueue: nil)

    private func request<T: Decodable & Sendable>(_ path: String, method: String = "GET", body: Data? = nil) async throws -> T {
        let url = origin.appending(path: "api/v1/\(path)")
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.httpShouldHandleCookies = false
        request.httpMethod = method
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        let (data, response) = try await Self.http.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw APIError.invalidResponse }
        switch http.statusCode {
        case 200...299: return try JSONDecoder().decode(T.self, from: data)
        case 401: throw APIError.unauthorized
        case 404: throw APIError.unavailable
        case 413: throw APIError.tooLarge
        default:
            let result = try? JSONDecoder().decode([String: String].self, from: data)
            throw APIError.rejected(result?["message"] ?? "Request failed (HTTP \(http.statusCode)).")
        }
    }
}
