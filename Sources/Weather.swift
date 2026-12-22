import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

enum Sky: String, CaseIterable {
    case clear, cloudy, fog, drizzle, rain, snow, storm

    // WMO weather codes, as Open-Meteo reports them.
    init(code: Int) {
        switch code {
        case 0, 1: self = .clear
        case 2, 3: self = .cloudy
        case 45, 48: self = .fog
        case 51...57: self = .drizzle
        case 61...67, 80...82: self = .rain
        case 71...77, 85, 86: self = .snow
        case 95...99: self = .storm
        default: self = .cloudy
        }
    }

    var words: String {
        switch self {
        case .clear: return "clear"
        case .cloudy: return "cloudy"
        case .fog: return "fog"
        case .drizzle: return "drizzle"
        case .rain: return "rain"
        case .snow: return "snow"
        case .storm: return "thunderstorm"
        }
    }
    var wet: Bool { self == .rain || self == .drizzle || self == .storm }
    var grey: Bool { self != .clear }
}

struct Place: Codable { var latitude: Double, longitude: Double, name: String }

struct Report { var sky: Sky, temperature: Double?, wind: Double? }

enum Weather {
    static let placeFile = URL(fileURLWithPath: ProcessInfo.processInfo.environment["HOME"] ?? NSHomeDirectory())
        .appendingPathComponent(".config/kissa/place.json")

    static func savedPlace() -> Place? {
        guard let data = try? Data(contentsOf: placeFile) else { return nil }
        return try? JSONDecoder().decode(Place.self, from: data)
    }

    static func save(_ place: Place) throws {
        try FileManager.default.createDirectory(at: placeFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(place).write(to: placeFile, options: .atomic)
    }

    private static func get(_ url: URL) -> Data? {
        var result: Data?
        let done = DispatchSemaphore(value: 0)
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.setValue("kissa", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: request) { data, response, _ in
            if (response as? HTTPURLResponse)?.statusCode == 200 { result = data }
            done.signal()
        }.resume()
        done.wait()
        return result
    }

    // Looks a city up with Open-Meteo's free geocoder.
    static func find(city: String) -> Place? {
        var c = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        c.queryItems = [URLQueryItem(name: "name", value: city), URLQueryItem(name: "count", value: "1")]
        guard let url = c.url, let data = get(url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let first = (json["results"] as? [[String: Any]])?.first,
              let lat = first["latitude"] as? Double, let lon = first["longitude"] as? Double else { return nil }
        let name = [first["name"] as? String, first["country"] as? String].compactMap { $0 }.joined(separator: ", ")
        return Place(latitude: lat, longitude: lon, name: name)
    }

    // Current conditions from Open-Meteo (free, no key). Only the coordinates are sent.
    static func current(at place: Place) -> Report? {
        var c = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        c.queryItems = [URLQueryItem(name: "latitude", value: String(format: "%.2f", place.latitude)),
                        URLQueryItem(name: "longitude", value: String(format: "%.2f", place.longitude)),
                        URLQueryItem(name: "current", value: "temperature_2m,weather_code,wind_speed_10m")]
        guard let url = c.url, let data = get(url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let now = json["current"] as? [String: Any], let code = now["weather_code"] as? Int else { return nil }
        return Report(sky: Sky(code: code), temperature: now["temperature_2m"] as? Double, wind: now["wind_speed_10m"] as? Double)
    }
}
