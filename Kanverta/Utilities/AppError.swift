import Foundation

enum AppError: LocalizedError {
    case networkUnavailable
    case apiError(String)
    case rateLimitExceeded
    case invalidConversion(String)
    case formulaParseError(String)
    case ocrFailed(String)
    case cameraPermissionDenied
    case dataCorrupted
    case unknownUnit(String)
    case divisionByZero

    var errorDescription: String? {
        switch self {
        case .networkUnavailable:
            return String(localized: "error.network.unavailable")
        case .apiError(let msg):
            return String(localized: "error.api \(msg)")
        case .rateLimitExceeded:
            return String(localized: "error.rate.limit")
        case .invalidConversion(let msg):
            return String(localized: "error.conversion \(msg)")
        case .formulaParseError(let msg):
            return String(localized: "error.formula \(msg)")
        case .ocrFailed(let msg):
            return String(localized: "error.ocr \(msg)")
        case .cameraPermissionDenied:
            return String(localized: "error.camera.permission")
        case .dataCorrupted:
            return String(localized: "error.data.corrupted")
        case .unknownUnit(let unit):
            return String(localized: "error.unknown.unit \(unit)")
        case .divisionByZero:
            return String(localized: "error.division.zero")
        }
    }
}
