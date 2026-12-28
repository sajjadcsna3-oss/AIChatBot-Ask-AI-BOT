import Foundation

/// Sends authenticated AI requests to Cloudflare. The OpenAI key stays in a Worker Secret.
enum AIProxyService {
    struct HealthStatus {
        let ready: Bool
        let checks: [String: Bool]
    }

    private struct ProxyReply: Decodable {
        let content: String?
        let tokens: Int?
        let ready: Bool?
        let error: String?
        let models: [String]?
        let dailyUsed: Int?
        let model: String?
        let checks: [String: Bool]?
        let operations: [String]?
    }

    private static let session = URLSession(configuration: .ephemeral)

    static func send(_ body: [String: Any], timeout: TimeInterval = 120) async throws -> (String, Int, Int?) {
        let result = try await post(body, timeout: timeout)
        guard let content = result.content, !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ChatError.badResponse
        }
        if let requestedModel = body["model"] as? String,
           requestedModel != ChatModel.luna.rawValue,
           result.model != requestedModel {
            throw ChatError.api("The selected model is not available from the AI service. Choose another model and try again.")
        }
        return (content, result.tokens ?? 0, result.dailyUsed)
    }

    static func checkStatus() async throws -> HealthStatus {
        let result = try await post(["operation": "status"], timeout: 25)
        let requiredChecks = ["chat", "coin", "images", "transcription", "speech", "quota"]
        let requiredOperations = ["chat", "coin", "imageGenerate", "imageEdit", "transcribe", "speech"]
        guard let checks = result.checks, let operations = result.operations,
              requiredChecks.allSatisfy({ checks[$0] != nil }),
              requiredOperations.allSatisfy({ operations.contains($0) }) else {
            throw ChatError.api("Update the Cloudflare Worker to check all AI tools.")
        }
        return HealthStatus(ready: result.ready == true && requiredChecks.allSatisfy({ checks[$0] == true }), checks: checks)
    }

    static func availableChatModels() async throws -> Set<String> {
        let result = try await post(["operation": "models"], timeout: 25)
        guard let models = result.models, models.contains(ChatModel.luna.rawValue) else {
            throw ChatError.api("The configured AI account has no available chat models.")
        }
        return Set(models)
    }

    private static func post(_ body: [String: Any], timeout: TimeInterval) async throws -> ProxyReply {
        let proxyURL = AppConfiguration.aiProxyURL
        for attempt in 0...1 {
            do {
                let token: String
                if attempt == 0 {
                    token = try await FirebaseHistoryService.shared.idToken()
                } else {
                    token = try await FirebaseHistoryService.shared.refreshIDToken()
                }
                var request = URLRequest(url: proxyURL, timeoutInterval: timeout)
                request.httpMethod = "POST"
                request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.httpBody = try JSONSerialization.data(withJSONObject: body)

                let (data, response) = try await session.data(for: request)
                guard let http = response as? HTTPURLResponse else { throw ChatError.badResponse }
                if http.statusCode == 401, attempt == 0 { continue }
                guard let object = try? JSONSerialization.jsonObject(with: data),
                      let json = object as? [String: Any] else {
                    if http.statusCode == 404 {
                        throw ChatError.api("The Cloudflare AI service is not deployed at its configured address. Check AIProxyURL and deploy the Worker.")
                    }
                    throw ChatError.api("The AI service returned an unreadable response (HTTP \(http.statusCode)). Check the deployed Cloudflare Worker.")
                }
                guard (200..<300).contains(http.statusCode) else {
                    let nestedError = json["error"] as? [String: Any]
                    let message = json["error"] as? String ?? nestedError?["message"] as? String
                    throw ChatError.api(message ?? "The AI request was rejected (HTTP \(http.statusCode)).")
                }
                return ProxyReply(
                    content: json["content"] as? String,
                    tokens: json["tokens"] as? Int,
                    ready: json["ready"] as? Bool,
                    error: json["error"] as? String,
                    models: json["models"] as? [String],
                    dailyUsed: json["dailyUsed"] as? Int,
                    model: json["model"] as? String,
                    checks: json["checks"] as? [String: Bool],
                    operations: json["operations"] as? [String]
                )
            } catch let error as URLError {
                switch error.code {
                case .cancelled: throw CancellationError()
                case .notConnectedToInternet, .networkConnectionLost:
                    throw ChatError.api("The internet connection was lost. Reconnect and try again.")
                case .timedOut:
                    throw ChatError.api("The AI request took too long. Please try again.")
                default:
                    throw ChatError.api("Could not reach the AI service. Please try again.")
                }
            }
        }
        throw ChatError.api("Your sign-in session could not access the AI service. Please try again.")
    }
}
