import Foundation

/// 设备码授权错误
enum DeviceFlowError: LocalizedError, Equatable {
    case noClientId
    case http(Int, String)
    case network(String)
    case decoding
    case denied
    case expired

    var errorDescription: String? {
        switch self {
        case .noClientId:
            return "还没有配置 OAuth App 的 Client ID"
        case .http(let code, _):
            return "请求失败（HTTP \(code)）"
        case .network(let msg):
            return "网络错误：\(msg)"
        case .decoding:
            return "返回数据解析失败"
        case .denied:
            return "授权被拒绝"
        case .expired:
            return "授权码已过期，请重新发起"
        }
    }
}

/// 设备码请求结果
struct DeviceCodeInfo: Equatable {
    let deviceCode: String
    let userCode: String
    let verificationUri: String
    let verificationUriComplete: String?
    let expiresIn: Int
    let interval: Int
}

/// 单次轮询结果
enum DeviceFlowPoll {
    case approved(String)
    case pending
    case slowDown
}

/// GitHub OAuth Device Flow（设备码授权）。
/// 纯客户端、无需后端与 client_secret；需要一个已启用 Device Flow 的 OAuth App / GitHub App 的 Client ID。
final class DeviceFlowService: Sendable {
    static let shared = DeviceFlowService()

    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 30
        session = URLSession(configuration: config)
    }

    /// 请求设备码
    func requestDeviceCode(clientId: String) async throws -> DeviceCodeInfo {
        var request = URLRequest(url: URL(string: "https://github.com/login/device/code")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = "client_id=\(clientId)&scope=public_repo".data(using: .utf8)

        let (data, http) = try await send(request)
        guard (200...299).contains(http.statusCode) else {
            throw DeviceFlowError.http(http.statusCode, String(data: Data(data.prefix(200)), encoding: .utf8) ?? "")
        }
        do {
            let raw = try JSONDecoder().decode(DeviceCodeRaw.self, from: data)
            return DeviceCodeInfo(
                deviceCode: raw.deviceCode,
                userCode: raw.userCode,
                verificationUri: raw.verificationUri,
                verificationUriComplete: raw.verificationUriComplete,
                expiresIn: raw.expiresIn,
                interval: raw.interval ?? 5
            )
        } catch {
            throw DeviceFlowError.decoding
        }
    }

    /// 单次轮询 access_token；pending / slowDown 由调用方继续等待，终态错误直接抛出。
    func pollAccessToken(clientId: String, deviceCode: String) async throws -> DeviceFlowPoll {
        var request = URLRequest(url: URL(string: "https://github.com/login/oauth/access_token")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let grant = "urn:ietf:params:oauth:grant-type:device_code"
        request.httpBody = "client_id=\(clientId)&device_code=\(deviceCode)&grant_type=\(grant)".data(using: .utf8)

        let (data, http) = try await send(request)

        let raw: TokenResponse
        do {
            raw = try JSONDecoder().decode(TokenResponse.self, from: data)
        } catch {
            throw DeviceFlowError.decoding
        }

        if let token = raw.accessToken, !token.isEmpty {
            return .approved(token)
        }
        switch raw.error {
        case "authorization_pending":
            return .pending
        case "slow_down":
            return .slowDown
        case "access_denied":
            throw DeviceFlowError.denied
        case "expired_token", "authorization_expired":
            throw DeviceFlowError.expired
        default:
            throw DeviceFlowError.http(http.statusCode, String(data: Data(data.prefix(200)), encoding: .utf8) ?? "")
        }
    }

    // MARK: - 内部

    private func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw DeviceFlowError.network(error.localizedDescription)
        }
        guard let http = response as? HTTPURLResponse else {
            throw DeviceFlowError.network("无效响应")
        }
        return (data, http)
    }
}

// MARK: - 私有 DTO

private struct DeviceCodeRaw: Decodable {
    let deviceCode: String
    let userCode: String
    let verificationUri: String
    let verificationUriComplete: String?
    let expiresIn: Int
    let interval: Int?

    enum CodingKeys: String, CodingKey {
        case deviceCode = "device_code"
        case userCode = "user_code"
        case verificationUri = "verification_uri"
        case verificationUriComplete = "verification_uri_complete"
        case expiresIn = "expires_in"
        case interval
    }
}

private struct TokenResponse: Decodable {
    let accessToken: String?
    let error: String?

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case error
    }
}
