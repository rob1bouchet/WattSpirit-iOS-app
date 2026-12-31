//
//  NetworkingManager.swift
//  WattSpiritiOS
//

import Foundation

enum NetworkingError: LocalizedError {
    case missingToken
    case badResponse

    var errorDescription: String? {
        switch self {
        case .missingToken: return "Session expired. Please sign in again."
        case .badResponse: return "The server returned an unexpected response."
        }
    }
}

struct NetworkingManager {
    static let loginURL = URL(string: "https://my.wattspirit.com/api/")!

    func login(username: String, password: String) async throws -> String {
        let credentials = "\(username):\(password)"
        guard let encodedCredentials = credentials.data(using: .utf8)?.base64EncodedString() else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: Self.loginURL)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Basic \(encodedCredentials)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("https://my.wattspirit.com/front/", forHTTPHeaderField: "Referer")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) else {
            throw NetworkingError.badResponse
        }

        let loginResponse = try JSONDecoder().decode(LoginResponse.self, from: data)
        return loginResponse.token
    }

    func fetchConsumption(from startDate: Date, to endDate: Date, token: String) async throws -> [ConsumptionData] {
        let calendar = Calendar(identifier: .iso8601)
        var results: [ConsumptionData] = []
        var chunkStart = calendar.startOfDay(for: startDate)
        let rangeEnd = endDate

        while chunkStart <= rangeEnd {
            let chunkEnd = calendar.date(byAdding: .day, value: 6, to: chunkStart)!
            let adjustedEnd = min(chunkEnd, rangeEnd)
            let dataChunk = try await fetchDataChunk(start: chunkStart, end: adjustedEnd, token: token)
            results.append(dataChunk)
            guard let nextStart = calendar.date(byAdding: .day, value: 7, to: chunkStart) else { break }
            chunkStart = nextStart
        }

        return results
    }

    private func fetchDataChunk(start: Date, end: Date, token: String) async throws -> ConsumptionData {
        let startTimestamp = Int(start.timeIntervalSince1970)
        let endTimestamp = Int(end.timeIntervalSince1970)

        let urlString = "https://my.wattspirit.com/api/smk/p1m/\(startTimestamp)/\(endTimestamp)"
        guard let url = URL(string: urlString) else {
            throw URLError(.badURL)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(token, forHTTPHeaderField: "Authorization")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkingError.badResponse
        }
        if httpResponse.statusCode == 401 {
            throw NetworkingError.missingToken
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            throw NetworkingError.badResponse
        }

        return try JSONDecoder().decode(ConsumptionData.self, from: data)
    }
}