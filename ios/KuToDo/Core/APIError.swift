import Foundation

enum APIError: LocalizedError {
    case unauthorized, unavailable, invalidResponse, tooLarge, invalidOrigin
    case rejected(String)

    var errorDescription: String? {
        switch self {
        case .unauthorized: "Sign in again to continue syncing."
        case .unavailable: "The requested item is unavailable."
        case .invalidResponse: "Unexpected response. Check the KuToDo server address and version."
        case .tooLarge: "This edit exceeds the server's 1 MB limit."
        case .invalidOrigin: "Enter an HTTPS server address without a path."
        case .rejected(let message): message
        }
    }
}
