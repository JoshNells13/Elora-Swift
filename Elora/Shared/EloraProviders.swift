import Foundation

// MARK: - Backend Configuration & Client (ERD & REST API v1)

enum EloraDataSourceMode: String, CaseIterable, Codable {
    case backendAPI = "ELORA Server (http://127.0.0.1:8000/api/v1)"
}

struct EloraAPIConfig: Codable, Equatable {
    var baseURLString: String = "http://127.0.0.1:8000/api/v1"
    var bearerToken: String = ""
    var careRecipientId: Int = 1
    var deviceId: Int = 1
    var deviceUuid: String = "7c9d9e7e-4a40-4e4f-9b64-5f5d2a0c7e11"
    var mode: EloraDataSourceMode = .backendAPI
    var simulateNetworkFailure: Bool = false
    var simulateWatchOffline: Bool = false
    
    var normalizedBaseURLString: String {
        var trimmed = baseURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        while trimmed.hasSuffix("/") {
            trimmed.removeLast()
        }
        return trimmed
            .replacingOccurrences(of: "http://localhost:", with: "http://127.0.0.1:")
            .replacingOccurrences(of: "http://localhost/", with: "http://127.0.0.1/")
    }
}

enum EloraNetworkError: LocalizedError {
    case invalidURL
    case simulatedOffline
    case unauthorizedCaregiverRelation
    case serverError(statusCode: Int, message: String)
    
    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Konfigurasi koneksi layanan belum lengkap. Silakan muat ulang aplikasi."
        case .simulatedOffline:
            return "Koneksi internet sedang terputus. Data tetap tersimpan sementara di perangkat dan akan disinkronkan saat koneksi kembali."
        case .unauthorizedCaregiverRelation:
            return "Akun Anda belum terhubung sebagai pendamping untuk profil lansia ini. Masukkan kode undangan keluarga terlebih dahulu."
        case .serverError(let code, let msg):
            return Self.friendlyServerMessage(statusCode: code, rawMessage: msg)
        }
    }
    
    static func userFriendlyMessage(from error: Error) -> String {
        if error is CancellationError {
            return "Permintaan dibatalkan. Silakan coba kembali."
        }
        
        if let networkError = error as? EloraNetworkError {
            return networkError.errorDescription ?? "Terjadi kendala sementara pada layanan. Silakan coba beberapa saat lagi."
        }
        
        if let urlError = error as? URLError {
            switch urlError.code {
            case .cancelled:
                return "Permintaan dibatalkan. Silakan coba kembali."
            case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed:
                return "Tidak ada koneksi internet. Periksa Wi-Fi atau paket data Anda, lalu coba lagi."
            case .timedOut:
                return "Koneksi terasa lambat dan waktu tunggu habis. Pastikan server Laravel Docker sedang berjalan lalu coba lagi."
            case .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed, .secureConnectionFailed:
                return "Layanan ELORA sedang tidak dapat dijangkau saat ini. Pastikan container Docker backend berjalan di port 8000."
            default:
                return "Koneksi internet sedang terganggu. Mohon periksa jaringan Anda dan coba lagi."
            }
        }
        
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain {
            switch nsError.code {
            case NSURLErrorCancelled:
                return "Permintaan dibatalkan. Silakan coba kembali."
            case NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost, NSURLErrorDataNotAllowed:
                return "Tidak ada koneksi internet. Periksa Wi-Fi atau paket data Anda, lalu coba lagi."
            case NSURLErrorTimedOut:
                return "Koneksi terasa lambat dan waktu tunggu habis. Pastikan server Laravel Docker sedang berjalan lalu coba lagi."
            default:
                return "Layanan ELORA sedang tidak dapat dijangkau saat ini. Mohon periksa jaringan Anda dan coba lagi."
            }
        }
        
        if error is DecodingError {
            return "Data dari layanan belum dapat dibaca dengan benar. Silakan muat ulang beberapa saat lagi."
        }
        
        return "Terjadi kendala sementara saat memproses permintaan Anda. Silakan coba lagi."
    }
    
    private static func friendlyServerMessage(statusCode: Int, rawMessage: String) -> String {
        let lower = rawMessage.lowercased()
        
        switch statusCode {
        case 400:
            return "Permintaan belum dapat diproses. Mohon periksa kembali data yang Anda masukkan."
        case 401:
            if lower.contains("credential") || lower.contains("password") || lower.contains("email") || lower.contains("invalid") || lower.contains("salah") || lower.contains("sesuai") {
                return "Email atau kata sandi yang Anda masukkan belum sesuai. Silakan periksa kembali."
            }
            return "Sesi akun Anda telah berakhir. Silakan masuk kembali untuk melanjutkan."
        case 403:
            return "Anda belum memiliki akses untuk tindakan ini. Pastikan akun Anda sudah terhubung dengan profil lansia."
        case 404:
            if lower.contains("invitation") || lower.contains("undangan") || lower.contains("token") || lower.contains("kode") {
                return "Kode undangan tidak ditemukan atau sudah tidak berlaku. Periksa kembali kode dari keluarga."
            }
            return "Data yang Anda cari belum ditemukan atau telah diperbarui."
        case 409:
            return "Data serupa sudah tercatat sebelumnya. Silakan periksa daftar yang sudah ada."
        case 422:
            if lower.contains("email") && (lower.contains("taken") || lower.contains("already") || lower.contains("sudah")) {
                return "Alamat email ini sudah terdaftar. Gunakan email lain atau masuk menggunakan akun yang sudah ada."
            }
            if lower.contains("tidak sesuai") || lower.contains("credential") || lower.contains("salah") || (lower.contains("email") && lower.contains("kata sandi")) {
                return "Email atau kata sandi tidak sesuai dengan akun terdaftar di server. Silakan periksa kembali."
            }
            if lower.contains("email") {
                return "Format alamat email belum valid. Pastikan penulisan email sudah benar (contoh: nama@email.com)."
            }
            if lower.contains("password") || lower.contains("sandi") {
                return "Kata sandi belum memenuhi syarat. Gunakan minimal 6 karakter."
            }
            if lower.contains("phone") || lower.contains("telepon") {
                return "Format nomor telepon belum sesuai. Periksa kembali nomor yang Anda masukkan."
            }
            if lower.contains("kode") || lower.contains("code") || lower.contains("invitation") {
                return "Kode yang dimasukkan tidak sesuai atau sudah kedaluwarsa. Mohon periksa kembali."
            }
            return "Beberapa data yang dimasukkan belum sesuai. Mohon periksa kembali isian Anda."
        case 429:
            return "Terlalu banyak percobaan dalam waktu singkat. Mohon tunggu sebentar lalu coba lagi."
        case 500...599:
            return "Layanan ELORA sedang mengalami gangguan sementara. Mohon tunggu sebentar dan coba kembali."
        default:
            return "Terjadi kendala sementara saat menyimpan atau memuat data. Silakan coba lagi."
        }
    }
}

// MARK: - Diagnostic Logger (Phase 5 & 6: Never logs passwords, tokens, or sensitive user info)

enum EloraAuthDiagnostics {
    private static let timeFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
    
    static func log(_ step: String, detail: String = "", durationMs: Double? = nil, startTime: Date? = nil) {
        let timestamp = timeFormatter.string(from: Date())
        let resolvedDurationMs = durationMs ?? startTime.map { Date().timeIntervalSince($0) * 1000.0 }
        let durationInfo = resolvedDurationMs.map { String(format: " [%.1f ms]", $0) } ?? ""
        let detailInfo = detail.isEmpty ? "" : " — \(detail)"
        print("[ELORA-AUTH \(timestamp)] \(step)\(durationInfo)\(detailInfo)")
    }
}

// MARK: - Backend API DTOs (Matching All 22 ERD Tables & Live Server JSON)

struct BackendDataEnvelope<T: Decodable>: Decodable {
    let data: T
}

struct BackendLoginRequestDTO: Encodable {
    let email: String
    let password: String
    let device_name: String?
}

struct BackendRegisterRequestDTO: Encodable {
    let name: String
    let email: String
    let phone: String
    let password: String
    let password_confirmation: String
    let role: String
    let device_name: String?
    let elderly_name: String?
    let relationship: String?
}

struct BackendLoginResponseDTO: Codable {
    let token: String?
    let access_token: String?
    let user: BackendUserDTO?
    
    var resolvedToken: String? {
        token ?? access_token
    }
}

/// ERD 3.1: `users`
struct BackendUserDTO: Codable {
    let id: Int
    var name: String
    var email: String?
    var phone: String?
    var role: String?
    var email_verified_at: String?
    var phone_verified_at: String?
    var is_active: Bool?
}

/// ERD 3.1: `care_recipients`
struct BackendCareRecipientRelationshipPivotDTO: Codable {
    var relationship: String?
    var is_primary: Bool?
    var escalation_order: Int?
    var can_view_location: Bool?
    var can_view_health: Bool?
    var can_manage_medication: Bool?
    var can_manage_profile: Bool?
    var consent_status: String?
}

struct BackendCareRecipientDTO: Codable {
    let id: Int
    var full_name: String
    var birth_date: String?
    var gender: String?
    var phone: String?
    var timezone: String?
    var status: String?
    var relationship_info: BackendCareRecipientRelationshipPivotDTO?
}

/// ERD 3.1: `caregiver_relationships`
struct BackendCaregiverRelationshipUserDTO: Codable {
    let id: Int?
    let name: String?
    let email: String?
    let phone: String?
}

struct BackendCaregiverRelationshipDTO: Codable {
    let id: Int
    let care_recipient_id: Int
    let user_id: Int?
    var user: BackendCaregiverRelationshipUserDTO?
    var relationship: String
    var escalation_order: Int?
    var is_primary: Bool?
    var can_view_location: Bool?
    var can_view_health: Bool?
    var can_manage_medication: Bool?
    var can_manage_profile: Bool?
    var consent_status: String
    
    var resolvedUserId: Int {
        user?.id ?? user_id ?? 0
    }
    
    var resolvedUserName: String {
        user?.name ?? "Caregiver"
    }
    
    var resolvedUserPhone: String {
        user?.phone ?? ""
    }
}

/// ERD 3.2: `device_capabilities`
struct BackendDeviceCapabilityDTO: Codable {
    let id: Int?
    let device_id: Int?
    let key: String?
    let capability_key: String?
    let is_supported: Bool
    let permission_status: String?
    let checked_at: String?
    
    var resolvedKey: String {
        key ?? capability_key ?? ""
    }
}

/// ERD 3.2: `devices`
struct BackendDeviceDTO: Codable {
    let id: Int?
    let care_recipient_id: Int?
    let device_uuid: String
    let platform: String
    var device_name: String?
    var model_identifier: String?
    var pairing_mode: String?
    var connection_status: String?
    var battery_level: Int?
    var last_seen_at: String?
    var last_sync_at: String?
    var is_active: Bool?
    var capabilities: [BackendDeviceCapabilityDTO]?
}

struct BackendRegisterDeviceRequestDTO: Encodable {
    let care_recipient_id: Int
    let device_uuid: String
    let platform: String
    let device_name: String
    let model_identifier: String
    let pairing_mode: String
    let capabilities: [BackendRegisterCapabilityItemDTO]
}

struct BackendRegisterCapabilityItemDTO: Encodable {
    let key: String
    let is_supported: Bool
    let permission_status: String
}

/// ERD 3.3: `health_records`
struct BackendHealthSampleSyncItemDTO: Codable {
    let idempotency_key: String
    let metric: String
    let value: Double
    let unit: String
    let measured_at: String
    let source: String
}

struct BackendHealthSyncRequestDTO: Codable {
    let device_uuid: String
    let samples: [BackendHealthSampleSyncItemDTO]
}

struct BackendHealthSyncResponseDTO: Codable {
    let accepted: Int?
    let duplicated: Int?
    let rejected: Int?
    let last_sync_at: String?
}

struct BackendHealthRecordDTO: Codable {
    let id: Int?
    let care_recipient_id: Int?
    let device_id: Int?
    let metric: String
    let value: Double?
    let value_numeric: Double?
    let value_text: String?
    let unit: String?
    let measured_at: String?
    let received_at: String?
    let source: String?
    let idempotency_key: String?
    
    var resolvedNumericValue: Double? {
        value ?? value_numeric
    }
    
    enum CodingKeys: String, CodingKey {
        case id, care_recipient_id, device_id, metric, value, value_numeric, value_text, unit, measured_at, received_at, source, idempotency_key
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(Int.self, forKey: .id)
        care_recipient_id = try container.decodeIfPresent(Int.self, forKey: .care_recipient_id)
        device_id = try container.decodeIfPresent(Int.self, forKey: .device_id)
        metric = try container.decode(String.self, forKey: .metric)
        if let doubleVal = try? container.decodeIfPresent(Double.self, forKey: .value) {
            value = doubleVal
        } else if let strVal = try? container.decodeIfPresent(String.self, forKey: .value), let parsed = Double(strVal) {
            value = parsed
        } else {
            value = nil
        }
        value_numeric = try container.decodeIfPresent(Double.self, forKey: .value_numeric)
        value_text = try container.decodeIfPresent(String.self, forKey: .value_text)
        unit = try container.decodeIfPresent(String.self, forKey: .unit)
        measured_at = try container.decodeIfPresent(String.self, forKey: .measured_at)
        received_at = try container.decodeIfPresent(String.self, forKey: .received_at)
        source = try container.decodeIfPresent(String.self, forKey: .source)
        idempotency_key = try container.decodeIfPresent(String.self, forKey: .idempotency_key)
    }
}

/// ERD 3.3: `location_records`
struct BackendLocationSyncRequestDTO: Codable {
    let device_uuid: String
    let idempotency_key: String
    let latitude: Double
    let longitude: Double
    let accuracy_m: Double
    let recorded_at: String
    let source: String
}

struct BackendLocationRecordDTO: Codable {
    let id: Int?
    let care_recipient_id: Int?
    let device_id: Int?
    let latitude: Double
    let longitude: Double
    let accuracy_m: Double?
    let altitude_m: Double?
    let speed_mps: Double?
    let address: String?
    let recorded_at: String?
    let received_at: String?
    let source: String?
    let idempotency_key: String?
}

/// ERD 3.3: `safe_zones`
struct BackendSafeZoneDTO: Codable {
    let id: Int?
    let care_recipient_id: Int?
    var name: String
    var latitude: Double
    var longitude: Double
    var radius_m: Int
    var is_active: Bool?
    var created_by: Int?
}

/// ERD 3.3: `journeys`
struct BackendJourneyDTO: Codable {
    let id: Int?
    let care_recipient_id: Int?
    let started_at: String?
    var ended_at: String?
    var destination_label: String?
    var status: String?
    var created_by: Int?
}

/// ERD 3.4: `emergency_events`, `escalation_logs`, `emergency_contacts`
struct BackendSOSLocationDTO: Codable {
    let latitude: Double
    let longitude: Double
    let accuracy_m: Double
    let recorded_at: String
}

struct BackendEmergencyCreateRequestDTO: Codable {
    let care_recipient_id: Int
    let device_uuid: String
    let event_type: String
    let severity: String
    let detection_method: String?
    let triggered_at: String
    let idempotency_key: String
    let description: String?
    let location: BackendSOSLocationDTO?
}

struct BackendEmergencyActorDTO: Codable {
    let id: Int?
    let name: String?
}

struct BackendEmergencyEventDTO: Codable {
    let id: Int
    let care_recipient_id: Int
    let device_id: Int?
    let event_type: String
    let severity: String
    var status: String
    let detection_method: String?
    let description: String?
    let location: BackendLocationRecordDTO?
    let triggered_at: String?
    var acknowledged_at: String?
    var acknowledged_by: BackendEmergencyActorDTO?
    var acknowledgment_note: String?
    var resolved_at: String?
    var resolved_by: BackendEmergencyActorDTO?
    var resolution_note: String?
    var escalations: [BackendEscalationLogDTO]?
}

struct BackendEscalationLogDTO: Codable {
    let id: Int
    let emergency_event_id: Int
    let contact_name: String?
    let contact_phone: String?
    let escalation_level: Int
    let channel: String
    var status: String
    let attempted_at: String?
    var responded_at: String?
    var response_note: String?
}

struct BackendAcknowledgeRequestDTO: Codable {
    let note: String
}

struct BackendResolveRequestDTO: Codable {
    let resolution_note: String
}

/// ERD 3.5: `medications`, `medication_schedules`, `medication_intakes`
struct BackendMedicationScheduleDTO: Codable {
    let id: Int?
    let scheduled_time: String?
    let start_date: String?
    let end_date: String?
    let repeat_rule: String?
    let timezone: String?
    let is_active: Bool?
}

struct BackendMedicationDTO: Codable {
    let id: Int?
    let care_recipient_id: Int?
    var name: String
    var dosage: String?
    var instructions: String?
    var stock_quantity: Double?
    var refill_threshold: Double?
    var is_active: Bool?
    var schedules: [BackendMedicationScheduleDTO]?
}

struct BackendMedicationIntakeDTO: Codable {
    let id: Int?
    let medication_id: Int?
    let medication_name: String?
    let scheduled_for: String?
    var status: String
    var confirmed_at: String?
    var confirmed_by: String?
    var note: String?
}

struct BackendMedicationConfirmRequestDTO: Codable {
    let status: String
    let confirmed_by: String
    let note: String?
}

/// ERD 3.5: `nutrition_guidelines` & `nutrition_logs`
struct BackendNutritionGuidelineDataDTO: Codable {
    let category: String?
    let recommendation: String?
    let restriction_notes: String?
}

struct BackendNutritionGuidelineDTO: Codable {
    let id: Int?
    let care_recipient_id: Int?
    let title: String
    let guideline_data: BackendNutritionGuidelineDataDTO?
    let source_note: String?
    let verified_at: String?
    let is_active: Bool?
}

struct BackendNutritionLogDataDTO: Codable {
    let water_glasses: Int?
    let sodium_mg: Int?
}

struct BackendNutritionLogDTO: Codable {
    let id: Int
    let care_recipient_id: Int?
    let meal_type: String?
    let description: String
    let nutrition_data: BackendNutritionLogDataDTO?
    let review_status: String?
    let logged_at: String?
}

struct BackendCreateNutritionLogRequestDTO: Encodable {
    let meal_type: String
    let description: String
    let nutrition_data: BackendNutritionLogDataDTO?
    let review_status: String
    let logged_at: String
}

/// ERD 3.6: `medical_profiles`, `medical_conditions`, `medical_allergies`, `emergency_contacts`, `notifications`
struct BackendMedicalConditionDTO: Codable {
    let id: Int?
    let name: String
    let notes: String?
    let is_active: Bool?
}

struct BackendMedicalAllergyDTO: Codable {
    let id: Int?
    let substance: String
    let reaction: String?
    let severity_note: String?
}

struct BackendEmergencyContactDTO: Codable {
    let id: Int?
    let name: String
    let phone: String
    let contact_type: String?
    let type: String?
    let relationship: String?
    let notes: String?
    let escalation_order: Int?
    let is_active: Bool?
    
    var resolvedType: String {
        contact_type ?? type ?? "local_trusted"
    }
}

struct BackendMedicalProfileDTO: Codable {
    let id: Int?
    let care_recipient_id: Int?
    var blood_type: String?
    var preferred_hospital: String?
    var emergency_notes: String?
    var conditions: [BackendMedicalConditionDTO]?
    var allergies: [BackendMedicalAllergyDTO]?
    var emergency_contacts: [BackendEmergencyContactDTO]?
    var updated_at: String?
}

struct BackendDashboardSummaryDTO: Codable {
    let active_journey: BackendJourneyDTO?
    let active_journeys: [BackendJourneyDTO]?
    let latest_location: BackendLocationRecordDTO?
    let open_emergencies: [BackendEmergencyEventDTO]?
}

struct BackendEmergencySummaryAllergyDTO: Codable {
    let substance: String
    let reaction: String?
}

struct BackendEmergencySummaryContactDTO: Codable {
    let name: String
    let phone: String
    let type: String?
}

struct BackendEmergencyMedicalSummaryDTO: Codable {
    let full_name: String?
    let birth_date: String?
    let blood_type: String?
    let preferred_hospital: String?
    let emergency_notes: String?
    let conditions: [String]?
    let allergies: [BackendEmergencySummaryAllergyDTO]?
    let emergency_contacts: [BackendEmergencySummaryContactDTO]?
}

struct BackendNotificationDTO: Codable {
    let id: Int
    let care_recipient_id: Int?
    let type: String?
    let title: String
    let body: String
    let priority: String?
    let delivery_status: String?
    var read_at: String?
    let created_at: String?
}

// MARK: - Live Backend API Client (Direct Connection to http://127.0.0.1:8000/api/v1)

final class EloraBackendAPIClient {
    static let shared = EloraBackendAPIClient()
    var config: EloraAPIConfig
    var session: URLSession
    
    private static func makeDefaultSession() -> URLSession {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 10.0
        configuration.timeoutIntervalForResource = 20.0
        configuration.waitsForConnectivity = false
        return URLSession(configuration: configuration)
    }
    
    init(config: EloraAPIConfig = EloraAPIConfig(), session: URLSession? = nil) {
        self.config = config
        self.session = session ?? Self.makeDefaultSession()
    }
    
    private static let isoFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()
    
    private static let fractionalIsoFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
    
    private static let simpleDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()
    
    static func isoString(from date: Date = Date()) -> String {
        isoFormatter.string(from: date)
    }
    
    static func parseDate(_ string: String?) -> Date? {
        guard let string, !string.isEmpty else { return nil }
        if let date = isoFormatter.date(from: string) {
            return date
        }
        if let date = fractionalIsoFormatter.date(from: string) {
            return date
        }
        return simpleDateFormatter.date(from: string)
    }
    
    /// Normalize `http://localhost:8000` -> `http://127.0.0.1:8000` to avoid IPv6 (`::1`) happy-eyeballs delay against Docker port forwarding on macOS
    private var normalizedBaseURLString: String {
        config.normalizedBaseURLString
    }
    
    func performRequest<T: Decodable>(
        endpoint: String,
        method: String = "GET",
        idempotencyKey: String? = nil,
        body: Data? = nil,
        timeoutInterval: TimeInterval? = nil
    ) async throws -> T {
        try Task.checkCancellation()
        if config.simulateNetworkFailure {
            throw EloraNetworkError.simulatedOffline
        }
        
        let trimmedBase = normalizedBaseURLString
        let trimmedEndpoint = endpoint.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: "\(trimmedBase)/\(trimmedEndpoint)") else {
            throw EloraNetworkError.invalidURL
        }
        
        let isAuthEndpoint = trimmedEndpoint.hasPrefix("auth/")
        let effectiveTimeout = timeoutInterval ?? (isAuthEndpoint ? 10.0 : 6.0)
        
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = effectiveTimeout
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !config.bearerToken.isEmpty {
            request.setValue("Bearer \(config.bearerToken)", forHTTPHeaderField: "Authorization")
        }
        if let idempotencyKey {
            request.setValue(idempotencyKey, forHTTPHeaderField: "Idempotency-Key")
        }
        request.httpBody = body
        
        let requestStart = Date()
        if isAuthEndpoint {
            EloraAuthDiagnostics.log("2. Request prepared", detail: "\(method) \(url.path) (timeout: \(Int(effectiveTimeout))s)")
            EloraAuthDiagnostics.log("3. Request sent", detail: "\(method) \(url.absoluteString)")
        }
        
        let (data, response) = try await session.data(for: request)
        try Task.checkCancellation()
        
        let networkDurationMs = Date().timeIntervalSince(requestStart) * 1000.0
        if isAuthEndpoint {
            EloraAuthDiagnostics.log("4. Response received", detail: "\(data.count) bytes", durationMs: networkDurationMs)
        }
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw EloraNetworkError.serverError(statusCode: 500, message: "Invalid HTTP response")
        }
        if isAuthEndpoint {
            EloraAuthDiagnostics.log("5. HTTP status code received", detail: "HTTP \(httpResponse.statusCode)")
        }
        
        guard (200...299).contains(httpResponse.statusCode) else {
            let errorText = Self.extractServerErrorMessage(from: data, statusCode: httpResponse.statusCode)
            throw EloraNetworkError.serverError(statusCode: httpResponse.statusCode, message: errorText)
        }
        
        let decodeStart = Date()
        let decoded: T = try await Task.detached(priority: .userInitiated) {
            let decoder = JSONDecoder()
            if let wrapped = try? decoder.decode(BackendDataEnvelope<T>.self, from: data) {
                return wrapped.data
            }
            return try decoder.decode(T.self, from: data)
        }.value
        
        if isAuthEndpoint {
            let decodeDurationMs = Date().timeIntervalSince(decodeStart) * 1000.0
            EloraAuthDiagnostics.log("6. Response decoding completed", detail: "\(T.self)", durationMs: decodeDurationMs)
        }
        return decoded
    }
    
    func performRawRequest(
        endpoint: String,
        method: String = "POST",
        idempotencyKey: String? = nil,
        body: Data? = nil,
        timeoutInterval: TimeInterval? = nil
    ) async throws -> (Int, Data) {
        try Task.checkCancellation()
        if config.simulateNetworkFailure {
            throw EloraNetworkError.simulatedOffline
        }
        
        let trimmedBase = normalizedBaseURLString
        let trimmedEndpoint = endpoint.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: "\(trimmedBase)/\(trimmedEndpoint)") else {
            throw EloraNetworkError.invalidURL
        }
        
        let isAuthEndpoint = trimmedEndpoint.hasPrefix("auth/")
        let effectiveTimeout = timeoutInterval ?? (isAuthEndpoint ? 10.0 : 6.0)
        
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = effectiveTimeout
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !config.bearerToken.isEmpty {
            request.setValue("Bearer \(config.bearerToken)", forHTTPHeaderField: "Authorization")
        }
        if let idempotencyKey {
            request.setValue(idempotencyKey, forHTTPHeaderField: "Idempotency-Key")
        }
        request.httpBody = body
        
        let (data, response) = try await session.data(for: request)
        try Task.checkCancellation()
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw EloraNetworkError.serverError(statusCode: 500, message: "Invalid HTTP response")
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            let errorText = Self.extractServerErrorMessage(from: data, statusCode: httpResponse.statusCode)
            throw EloraNetworkError.serverError(statusCode: httpResponse.statusCode, message: errorText)
        }
        return (httpResponse.statusCode, data)
    }
    
    private static func extractServerErrorMessage(from data: Data, statusCode: Int) -> String {
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let errors = json["errors"] as? [String: Any] {
                for (_, value) in errors {
                    if let messages = value as? [String], let first = messages.first, !first.isEmpty {
                        return first
                    }
                    if let single = value as? String, !single.isEmpty {
                        return single
                    }
                }
            }
            if let message = json["message"] as? String, !message.isEmpty {
                return message
            }
        }
        return String(data: data, encoding: .utf8) ?? "HTTP \(statusCode)"
    }
    
    // MARK: - Live REST API v1 Endpoints
    
    /// POST /auth/login
    func login(email: String, password: String) async throws -> BackendLoginResponseDTO {
        let payload = BackendLoginRequestDTO(email: email, password: password, device_name: "ELORA iOS & watchOS")
        let data = try JSONEncoder().encode(payload)
        return try await performRequest(endpoint: "/auth/login", method: "POST", body: data, timeoutInterval: 10.0)
    }
    
    /// POST /auth/register
    func register(name: String, email: String, phone: String, password: String, elderlyName: String?, relationship: String?) async throws -> BackendLoginResponseDTO {
        let payload = BackendRegisterRequestDTO(
            name: name,
            email: email,
            phone: phone,
            password: password,
            password_confirmation: password,
            role: "caregiver",
            device_name: "ELORA iOS & watchOS",
            elderly_name: elderlyName,
            relationship: relationship
        )
        let data = try JSONEncoder().encode(payload)
        return try await performRequest(endpoint: "/auth/register", method: "POST", body: data, timeoutInterval: 10.0)
    }
    
    /// POST /auth/logout
    func logout() async throws {
        _ = try await performRawRequest(endpoint: "/auth/logout", method: "POST")
    }
    
    /// GET /me
    func fetchCurrentUser() async throws -> BackendUserDTO {
        try await performRequest(endpoint: "/me", method: "GET")
    }
    
    /// GET /care-recipients
    func fetchCareRecipients() async throws -> [BackendCareRecipientDTO] {
        try await performRequest(endpoint: "/care-recipients", method: "GET")
    }
    
    /// PATCH /care-recipients/{id}
    func updateCareRecipient(
        careRecipientId: Int,
        fullName: String,
        birthDateString: String,
        gender: String,
        phone: String,
        timezone: String
    ) async throws -> BackendCareRecipientDTO {
        let payload: [String: Any] = [
            "full_name": fullName,
            "birth_date": birthDateString,
            "gender": gender,
            "phone": phone,
            "timezone": timezone
        ]
        let body = try JSONSerialization.data(withJSONObject: payload)
        return try await performRequest(endpoint: "/care-recipients/\(careRecipientId)", method: "PATCH", body: body)
    }
    
    /// GET /care-recipients/{id}/caregivers
    func fetchCaregiverRelationships(careRecipientId: Int) async throws -> [BackendCaregiverRelationshipDTO] {
        try await performRequest(endpoint: "/care-recipients/\(careRecipientId)/caregivers", method: "GET")
    }
    
    /// POST /caregiver-invitations/{token}/accept
    func acceptCaregiverInvitation(token: String) async throws {
        _ = try await performRawRequest(endpoint: "/caregiver-invitations/\(token)/accept", method: "POST")
    }
    
    /// POST /devices/register
    func registerDevice(
        careRecipientId: Int,
        deviceName: String,
        platform: String = "watchos",
        modelIdentifier: String = "Watch7,3",
        batteryLevel: Int? = 88
    ) async throws -> BackendDeviceDTO {
        let payload = BackendRegisterDeviceRequestDTO(
            care_recipient_id: careRecipientId,
            device_uuid: config.deviceUuid,
            platform: platform,
            device_name: deviceName,
            model_identifier: modelIdentifier,
            pairing_mode: "family_setup",
            capabilities: [
                BackendRegisterCapabilityItemDTO(key: "heart_rate", is_supported: true, permission_status: "granted"),
                BackendRegisterCapabilityItemDTO(key: "spo2", is_supported: true, permission_status: "granted"),
                BackendRegisterCapabilityItemDTO(key: "fall_detection", is_supported: true, permission_status: "granted"),
                BackendRegisterCapabilityItemDTO(key: "location", is_supported: true, permission_status: "granted"),
                BackendRegisterCapabilityItemDTO(key: "sleep", is_supported: true, permission_status: "granted")
            ]
        )
        let body = try JSONEncoder().encode(payload)
        return try await performRequest(endpoint: "/devices/register", method: "POST", body: body)
    }
    
    /// PATCH /devices/{id}/status
    func updateDeviceStatus(deviceId: Int, connectionStatus: String, batteryLevel: Int?) async throws {
        var payload: [String: Any] = [
            "connection_status": connectionStatus
        ]
        if let batteryLevel {
            payload["battery_level"] = batteryLevel
        }
        let body = try JSONSerialization.data(withJSONObject: payload)
        _ = try await performRawRequest(endpoint: "/devices/\(deviceId)/status", method: "PATCH", body: body)
    }
    
    /// GET /care-recipients/{id}/devices
    func fetchDevices(careRecipientId: Int) async throws -> [BackendDeviceDTO] {
        try await performRequest(endpoint: "/care-recipients/\(careRecipientId)/devices", method: "GET")
    }
    
    /// POST /health/sync
    func syncHealthSamples(_ samples: [BackendHealthSampleSyncItemDTO]) async throws -> BackendHealthSyncResponseDTO {
        let payload = BackendHealthSyncRequestDTO(device_uuid: config.deviceUuid, samples: samples)
        let body = try JSONEncoder().encode(payload)
        return try await performRequest(endpoint: "/health/sync", method: "POST", body: body)
    }
    
    /// GET /care-recipients/{id}/health/latest
    func fetchLatestHealthRecords(careRecipientId: Int) async throws -> [BackendHealthRecordDTO] {
        let (_, data) = try await performRawRequest(endpoint: "/care-recipients/\(careRecipientId)/health/latest", method: "GET")
        let decoder = JSONDecoder()
        if let keyed = try? decoder.decode(BackendDataEnvelope<[String: BackendHealthRecordDTO]>.self, from: data) {
            return Array(keyed.data.values)
        }
        if let list = try? decoder.decode(BackendDataEnvelope<[BackendHealthRecordDTO]>.self, from: data) {
            return list.data
        }
        return []
    }
    
    /// GET /care-recipients/{id}/health
    func fetchHealthHistory(careRecipientId: Int) async throws -> [BackendHealthRecordDTO] {
        try await performRequest(endpoint: "/care-recipients/\(careRecipientId)/health", method: "GET")
    }
    
    /// POST /location/sync
    func syncLocation(latitude: Double, longitude: Double, accuracy: Double, idempotencyKey: String) async throws -> BackendLocationRecordDTO {
        let payload = BackendLocationSyncRequestDTO(
            device_uuid: config.deviceUuid,
            idempotency_key: idempotencyKey,
            latitude: latitude,
            longitude: longitude,
            accuracy_m: accuracy,
            recorded_at: Self.isoString(),
            source: "core_location"
        )
        let body = try JSONEncoder().encode(payload)
        return try await performRequest(endpoint: "/location/sync", method: "POST", idempotencyKey: idempotencyKey, body: body)
    }
    
    /// GET /care-recipients/{id}/location/latest
    func fetchLatestLocation(careRecipientId: Int) async throws -> BackendLocationRecordDTO? {
        try? await performRequest(endpoint: "/care-recipients/\(careRecipientId)/location/latest", method: "GET")
    }
    
    /// GET /care-recipients/{id}/location/history
    func fetchLocationHistory(careRecipientId: Int) async throws -> [BackendLocationRecordDTO] {
        try await performRequest(endpoint: "/care-recipients/\(careRecipientId)/location/history", method: "GET")
    }
    
    /// GET /care-recipients/{id}/safe-zones
    func fetchSafeZones(careRecipientId: Int) async throws -> [BackendSafeZoneDTO] {
        try await performRequest(endpoint: "/care-recipients/\(careRecipientId)/safe-zones", method: "GET")
    }
    
    /// POST /care-recipients/{id}/safe-zones
    func createSafeZone(careRecipientId: Int, name: String, latitude: Double, longitude: Double, radiusMeters: Int) async throws -> BackendSafeZoneDTO {
        let payload: [String: Any] = [
            "name": name,
            "latitude": latitude,
            "longitude": longitude,
            "radius_m": max(radiusMeters, 20),
            "is_active": true
        ]
        let body = try JSONSerialization.data(withJSONObject: payload)
        return try await performRequest(endpoint: "/care-recipients/\(careRecipientId)/safe-zones", method: "POST", body: body)
    }
    
    /// DELETE /safe-zones/{safeZoneId}
    func deleteSafeZone(safeZoneId: Int) async throws {
        _ = try await performRawRequest(endpoint: "/safe-zones/\(safeZoneId)", method: "DELETE")
    }
    
    /// POST /care-recipients/{id}/journeys
    func startJourney(careRecipientId: Int, destinationLabel: String?) async throws -> BackendJourneyDTO {
        let payload = ["destination_label": destinationLabel ?? ""]
        let body = try JSONSerialization.data(withJSONObject: payload)
        return try await performRequest(endpoint: "/care-recipients/\(careRecipientId)/journeys", method: "POST", body: body)
    }
    
    /// PATCH /journeys/{journeyId}
    func updateJourneyStatus(journeyId: Int, status: String = "completed") async throws {
        let payload = ["status": status, "ended_at": Self.isoString()]
        let body = try JSONSerialization.data(withJSONObject: payload)
        _ = try await performRawRequest(endpoint: "/journeys/\(journeyId)", method: "PATCH", body: body)
    }
    
    /// GET /care-recipients/{id}/emergencies
    func fetchEmergencies(careRecipientId: Int) async throws -> [BackendEmergencyEventDTO] {
        try await performRequest(endpoint: "/care-recipients/\(careRecipientId)/emergencies", method: "GET")
    }
    
    /// GET /emergencies/{eventId}/escalations
    func fetchEmergencyEscalations(eventId: Int) async throws -> [BackendEscalationLogDTO] {
        try await performRequest(endpoint: "/emergencies/\(eventId)/escalations", method: "GET")
    }
    
    /// POST /emergencies
    func createEmergencyEvent(
        careRecipientId: Int,
        eventType: String,
        severity: String,
        detectionMethod: String = "manual",
        description: String?,
        idempotencyKey: String,
        location: LocationSample?
    ) async throws -> BackendEmergencyEventDTO {
        let locDTO = location.map {
            BackendSOSLocationDTO(
                latitude: $0.latitude,
                longitude: $0.longitude,
                accuracy_m: $0.accuracyMeters,
                recorded_at: Self.isoString(from: $0.timestamp)
            )
        }
        let payload = BackendEmergencyCreateRequestDTO(
            care_recipient_id: careRecipientId,
            device_uuid: config.deviceUuid,
            event_type: eventType,
            severity: severity,
            detection_method: detectionMethod,
            triggered_at: Self.isoString(),
            idempotency_key: idempotencyKey,
            description: description,
            location: locDTO
        )
        let body = try JSONEncoder().encode(payload)
        return try await performRequest(endpoint: "/emergencies", method: "POST", idempotencyKey: idempotencyKey, body: body)
    }
    
    /// POST /emergencies/{eventId}/acknowledge
    func acknowledgeEmergency(eventId: String, note: String) async throws -> BackendEmergencyEventDTO {
        let payload = BackendAcknowledgeRequestDTO(note: note)
        let body = try JSONEncoder().encode(payload)
        return try await performRequest(endpoint: "/emergencies/\(eventId)/acknowledge", method: "POST", body: body)
    }
    
    /// POST /emergencies/{eventId}/resolve
    func resolveEmergency(eventId: String, resolutionNote: String) async throws -> BackendEmergencyEventDTO {
        let payload = BackendResolveRequestDTO(resolution_note: resolutionNote)
        let body = try JSONEncoder().encode(payload)
        return try await performRequest(endpoint: "/emergencies/\(eventId)/resolve", method: "POST", body: body)
    }
    
    /// GET /care-recipients/{id}/medications
    func fetchMedications(careRecipientId: Int) async throws -> [BackendMedicationDTO] {
        try await performRequest(endpoint: "/care-recipients/\(careRecipientId)/medications", method: "GET")
    }
    
    /// GET /care-recipients/{id}/medication-history
    func fetchMedicationIntakes(careRecipientId: Int) async throws -> [BackendMedicationIntakeDTO] {
        try await performRequest(endpoint: "/care-recipients/\(careRecipientId)/medication-history", method: "GET")
    }
    
    /// POST /care-recipients/{id}/medications
    func createMedication(careRecipientId: Int, name: String, dosage: String, instructions: String, stock: Int, scheduledTime: String = "08:00") async throws -> BackendMedicationDTO {
        let payload: [String: Any] = [
            "name": name,
            "dosage": dosage,
            "instructions": instructions,
            "stock_quantity": stock,
            "refill_threshold": 5
        ]
        let body = try JSONSerialization.data(withJSONObject: payload)
        let created: BackendMedicationDTO = try await performRequest(endpoint: "/care-recipients/\(careRecipientId)/medications", method: "POST", body: body)
        if let medId = created.id {
            let normalizedTime = scheduledTime.components(separatedBy: " ").first ?? "08:00"
            let schedPayload: [String: Any] = [
                "scheduled_time": normalizedTime.count == 5 ? normalizedTime : "08:00",
                "start_date": String(Self.isoString().prefix(10)),
                "repeat_rule": "daily",
                "timezone": "Asia/Jakarta"
            ]
            if let schedBody = try? JSONSerialization.data(withJSONObject: schedPayload) {
                _ = try? await performRawRequest(endpoint: "/medications/\(medId)/schedules", method: "POST", body: schedBody)
            }
        }
        return created
    }
    
    /// PATCH /medications/{medicationId}
    func updateMedication(
        medicationId: Int,
        name: String,
        dosage: String,
        instructions: String,
        stock: Int,
        refillThreshold: Int = 5
    ) async throws -> BackendMedicationDTO {
        let payload: [String: Any] = [
            "name": name,
            "dosage": dosage,
            "instructions": instructions,
            "stock_quantity": stock,
            "refill_threshold": refillThreshold
        ]
        let body = try JSONSerialization.data(withJSONObject: payload)
        return try await performRequest(endpoint: "/medications/\(medicationId)", method: "PATCH", body: body)
    }
    
    /// DELETE /medications/{medicationId}
    func deleteMedication(medicationId: Int) async throws {
        _ = try await performRawRequest(endpoint: "/medications/\(medicationId)", method: "DELETE")
    }
    
    /// POST /medication-intakes/{intakeId}/confirm
    func confirmMedicationIntake(intakeId: String, status: String, confirmedBy: String, note: String?) async throws {
        let payload = BackendMedicationConfirmRequestDTO(status: status, confirmed_by: confirmedBy, note: note)
        let body = try JSONEncoder().encode(payload)
        _ = try await performRawRequest(endpoint: "/medication-intakes/\(intakeId)/confirm", method: "POST", body: body)
    }
    
    /// GET /care-recipients/{id}/nutrition-guidelines
    func fetchNutritionGuidelines(careRecipientId: Int) async throws -> [BackendNutritionGuidelineDTO] {
        try await performRequest(endpoint: "/care-recipients/\(careRecipientId)/nutrition-guidelines", method: "GET")
    }
    
    /// GET /care-recipients/{id}/nutrition-logs
    func fetchNutritionLogs(careRecipientId: Int) async throws -> [BackendNutritionLogDTO] {
        try await performRequest(endpoint: "/care-recipients/\(careRecipientId)/nutrition-logs", method: "GET")
    }
    
    /// POST /care-recipients/{id}/nutrition-logs
    func createNutritionLog(careRecipientId: Int, mealType: String, description: String, reviewStatus: String, waterGlasses: Int = 1, sodiumMg: Int? = nil) async throws -> BackendNutritionLogDTO {
        let validMealType: String = {
            let lower = mealType.lowercased()
            if lower.contains("sarapan") || lower.contains("breakfast") { return "breakfast" }
            if lower.contains("siang") || lower.contains("lunch") { return "lunch" }
            if lower.contains("malam") || lower.contains("dinner") { return "dinner" }
            if lower.contains("camilan") || lower.contains("snack") { return "snack" }
            return "other"
        }()
        let payload = BackendCreateNutritionLogRequestDTO(
            meal_type: validMealType,
            description: description,
            nutrition_data: BackendNutritionLogDataDTO(water_glasses: waterGlasses, sodium_mg: sodiumMg),
            review_status: reviewStatus,
            logged_at: Self.isoString()
        )
        let body = try JSONEncoder().encode(payload)
        return try await performRequest(endpoint: "/care-recipients/\(careRecipientId)/nutrition-logs", method: "POST", body: body)
    }
    
    /// GET /care-recipients/{id}/medical-id
    func fetchMedicalID(careRecipientId: Int) async throws -> BackendMedicalProfileDTO {
        try await performRequest(endpoint: "/care-recipients/\(careRecipientId)/medical-id", method: "GET")
    }
    
    /// PATCH /care-recipients/{id}/medical-id
    func updateMedicalID(
        careRecipientId: Int,
        bloodType: String,
        preferredHospital: String,
        emergencyNotes: String,
        conditions: [MedicalConditionItem],
        allergies: [MedicalAllergyItem],
        backupContacts: [BackupEmergencyContactItem]
    ) async throws -> BackendMedicalProfileDTO {
        let conditionsPayload: [[String: Any]] = conditions.map { item in
            [
                "name": item.name,
                "notes": item.notes,
                "is_active": item.isActive
            ]
        }
        let allergiesPayload: [[String: Any]] = allergies.map { item in
            [
                "substance": item.substance,
                "reaction": item.reaction,
                "severity_note": item.severityNote
            ]
        }
        let contactsPayload: [[String: Any]] = backupContacts.map { item in
            [
                "name": item.name,
                "phone": item.phone,
                "contact_type": item.category.rawValue,
                "escalation_order": item.escalationOrder,
                "consent_status": "granted",
                "is_active": item.isActive
            ]
        }
        let payload: [String: Any] = [
            "blood_type": bloodType,
            "preferred_hospital": preferredHospital,
            "emergency_notes": emergencyNotes,
            "conditions": conditionsPayload,
            "allergies": allergiesPayload,
            "emergency_contacts": contactsPayload
        ]
        let body = try JSONSerialization.data(withJSONObject: payload)
        return try await performRequest(endpoint: "/care-recipients/\(careRecipientId)/medical-id", method: "PATCH", body: body)
    }
    
    /// GET /care-recipients/{id}/dashboard
    func fetchDashboardSummary(careRecipientId: Int) async throws -> BackendDashboardSummaryDTO? {
        try? await performRequest(endpoint: "/care-recipients/\(careRecipientId)/dashboard", method: "GET")
    }
    
    /// GET /care-recipients/{id}/emergency-medical-summary
    func fetchEmergencyMedicalSummary(careRecipientId: Int) async throws -> BackendEmergencyMedicalSummaryDTO {
        try await performRequest(endpoint: "/care-recipients/\(careRecipientId)/emergency-medical-summary", method: "GET")
    }
    
    /// GET /notifications
    func fetchNotifications() async throws -> [BackendNotificationDTO] {
        try await performRequest(endpoint: "/notifications", method: "GET")
    }
    
    /// POST /notifications/{id}/read
    func markNotificationAsRead(notificationId: Int) async throws {
        _ = try await performRawRequest(endpoint: "/notifications/\(notificationId)/read", method: "POST")
    }
    
    /// POST /devices/push-token
    func registerPushToken(_ token: String) async throws {
        let payload: [String: Any] = [
            "device_uuid": config.deviceUuid,
            "platform": "ios",
            "push_token": token
        ]
        let body = try JSONSerialization.data(withJSONObject: payload)
        _ = try await performRawRequest(endpoint: "/devices/push-token", method: "POST", body: body)
    }
}

// MARK: - Push Notification, Sound & Watch Haptic Vibration Service

import UserNotifications
import AVFoundation
#if os(watchOS)
import WatchKit
#elseif canImport(UIKit)
import UIKit
import AudioToolbox
#endif

@MainActor
final class EloraNotificationAndHapticService: NSObject, UNUserNotificationCenterDelegate {
    static let shared = EloraNotificationAndHapticService()
    
    private var didRequestPermission = false
    /// Stores the last time a notification key was sent; prevents repeated notification iterations
    private var lastNotificationTimes: [String: Date] = [:]
    /// Stores the last time a canonical notification group was sent; blocks cross-source duplicates (Watch + Phone + Server Poll)
    private var lastGroupNotificationTimes: [String: Date] = [:]
    /// Stores incident keys that should only fire ONCE until explicitly cleared/resolved
    private var firedOnceIncidentKeys: Set<String> = []
    /// Stores active urgent incident groups that must fire strictly ONCE until resolved/turned off
    private var activeUrgentIncidentGroups: Set<String> = []
    private let deduplicationWindowSeconds: TimeInterval = 300.0
    private let groupCooldownSeconds: TimeInterval = 20.0
    
    // Continuous Incoming Call / SOS Alarm Ringtone State
    private(set) var isSOSAlarmRinging: Bool = false
    private(set) var activeAlarmTitle: String = ""
    private(set) var activeAlarmSubtitle: String = ""
    private(set) var activeAlarmIncidentKey: String? = nil
    private var ringingLoopTask: Task<Void, Never>? = nil
    private var speechSynthesizer: AVSpeechSynthesizer? = nil
    var onAlarmStateChanged: ((Bool) -> Void)?
    
    private override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }
    
    func requestNotificationPermission() {
        guard !didRequestPermission else { return }
        didRequestPermission = true
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }
    
    func triggerWatchVibration(isUrgent: Bool = false) {
        #if os(watchOS)
        WKInterfaceDevice.current().play(isUrgent ? .retry : .notification)
        #elseif canImport(UIKit)
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(isUrgent ? .warning : .success)
        AudioServicesPlaySystemSound(isUrgent ? 1005 : 1007)
        #endif
    }
    
    private func canonicalIncidentGroup(for category: String, key: String, title: String) -> String {
        let upperCat = category.uppercased()
        let combined = "\(upperCat)|\(key.lowercased())|\(title.lowercased())"
        if combined.contains("fall") || combined.contains("jatuh") {
            return "EMERGENCY_FALL"
        }
        if combined.contains("manual_help") || combined.contains("assist") || combined.contains("butuh bantuan") {
            return "EMERGENCY_ASSIST"
        }
        if combined.contains("sos") {
            return "EMERGENCY_SOS"
        }
        if upperCat.contains("HEALTH") || combined.contains("health") || combined.contains("vital") || combined.contains("anomali") {
            return "HEALTH_ANOMALY"
        }
        if upperCat.contains("GEOFENCE") || combined.contains("geofence") || combined.contains("zona aman") || combined.contains("area aman") {
            return "GEOFENCE_EXIT"
        }
        if upperCat.contains("MEDICATION") || combined.contains("obat") {
            return "MEDICATION"
        }
        if upperCat.contains("MEAL") || combined.contains("makan") {
            return "MEAL"
        }
        return upperCat
    }
    
    /// Sends a SINGLE push notification (no repeated banner spam).
    /// If `startIncomingCallRingtone` is true (e.g., SOS Darurat / Butuh Bantuan),
    /// the banner fires ONCE while a continuous phone-call-style ringing sound plays until turned off.
    func scheduleImmediatePushNotification(
        title: String,
        body: String,
        category: String,
        isUrgent: Bool = false,
        deduplicationKey: String? = nil,
        startIncomingCallRingtone: Bool = false
    ) {
        requestNotificationPermission()
        
        let key = deduplicationKey ?? "\(category)|\(title)"
        let groupKey = canonicalIncidentGroup(for: category, key: key, title: title)
        let now = Date()
        
        // 1. Strict one-shot check for active incidents or identical keys
        if firedOnceIncidentKeys.contains(key) || activeUrgentIncidentGroups.contains(groupKey) {
            if startIncomingCallRingtone && !isSOSAlarmRinging {
                startContinuousSOSRingtone(title: title, subtitle: body, incidentKey: groupKey)
            }
            return
        }
        // 2. Cooldown check both by exact key and canonical incident group (stops Watch + Phone + Backend poll duplicates)
        if let lastSent = lastNotificationTimes[key],
           now.timeIntervalSince(lastSent) < deduplicationWindowSeconds {
            if startIncomingCallRingtone && !isSOSAlarmRinging {
                startContinuousSOSRingtone(title: title, subtitle: body, incidentKey: groupKey)
            }
            return
        }
        if let lastGroupSent = lastGroupNotificationTimes[groupKey],
           now.timeIntervalSince(lastGroupSent) < groupCooldownSeconds {
            if startIncomingCallRingtone && !isSOSAlarmRinging {
                startContinuousSOSRingtone(title: title, subtitle: body, incidentKey: groupKey)
            }
            return
        }
        
        lastNotificationTimes[key] = now
        lastGroupNotificationTimes[groupKey] = now
        if deduplicationKey != nil || isUrgent || groupKey.hasPrefix("EMERGENCY") {
            firedOnceIncidentKeys.insert(key)
        }
        if groupKey.hasPrefix("EMERGENCY") || groupKey == "HEALTH_ANOMALY" || groupKey == "GEOFENCE_EXIT" {
            activeUrgentIncidentGroups.insert(groupKey)
        }
        
        triggerWatchVibration(isUrgent: isUrgent)
        
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.categoryIdentifier = category
        
        // Use deterministic ID per canonical group so iOS updates/replaces rather than stacking duplicate banners
        let safeId = "ELORA-\(groupKey)"
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [safeId])
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [safeId])
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.3, repeats: false)
        let request = UNNotificationRequest(
            identifier: safeId,
            content: content,
            trigger: trigger
        )
        UNUserNotificationCenter.current().add(request)
        
        // If urgent SOS / Need Assistance, start phone-call style continuous ringing sound (without repeating banner)
        if startIncomingCallRingtone {
            startContinuousSOSRingtone(title: title, subtitle: body, incidentKey: groupKey)
        }
    }
    
    /// Starts a continuous phone-call-like ringing sound + haptic loop for SOS / Need Assistance
    /// WITHOUT spawning repeated push notification banners. Can be turned off anytime.
    func startContinuousSOSRingtone(title: String, subtitle: String, incidentKey: String? = nil) {
        activeAlarmTitle = title
        activeAlarmSubtitle = subtitle
        if let incidentKey {
            activeAlarmIncidentKey = incidentKey
        }
        guard !isSOSAlarmRinging else { return }
        isSOSAlarmRinging = true
        onAlarmStateChanged?(true)
        
        ringingLoopTask?.cancel()
        ringingLoopTask = Task { @MainActor [weak self] in
            var ringCycle = 0
            while !Task.isCancelled {
                guard let self, self.isSOSAlarmRinging else { break }
                self.playSingleCallRingPulse(cycle: ringCycle)
                ringCycle += 1
                // Auto safety timeout after ~60 cycles (~2 minutes) if untouched
                if ringCycle >= 60 {
                    self.stopContinuousSOSRingtone()
                    break
                }
                try? await Task.sleep(nanoseconds: 2_000_000_000) // Ring every 2.0 seconds like an incoming call
            }
        }
    }
    
    private func playSingleCallRingPulse(cycle: Int) {
        #if os(watchOS)
        WKInterfaceDevice.current().play(.retry)
        #elseif canImport(UIKit)
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.error)
        // System sound 1005 (Alarm/Ringtone alert) + vibrate 4095
        AudioServicesPlaySystemSound(1005)
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        #endif
    }
    
    /// Stops the continuous SOS / Need Assistance ringing sound immediately
    func stopContinuousSOSRingtone(clearIncidentKey: Bool = false) {
        ringingLoopTask?.cancel()
        ringingLoopTask = nil
        if isSOSAlarmRinging {
            isSOSAlarmRinging = false
            onAlarmStateChanged?(false)
        }
        if clearIncidentKey {
            if let key = activeAlarmIncidentKey {
                firedOnceIncidentKeys.remove(key)
                activeUrgentIncidentGroups.remove(key)
                lastNotificationTimes.removeValue(forKey: key)
                lastGroupNotificationTimes.removeValue(forKey: key)
            }
            firedOnceIncidentKeys.removeAll()
            activeUrgentIncidentGroups.removeAll()
            lastGroupNotificationTimes.removeValue(forKey: "EMERGENCY_SOS")
            lastGroupNotificationTimes.removeValue(forKey: "EMERGENCY_ASSIST")
            lastGroupNotificationTimes.removeValue(forKey: "EMERGENCY_FALL")
            lastGroupNotificationTimes.removeValue(forKey: "HEALTH_ANOMALY")
        }
        activeAlarmTitle = ""
        activeAlarmSubtitle = ""
        activeAlarmIncidentKey = nil
    }
    
    func resetIncidentDeduplication(for key: String? = nil) {
        if let key {
            firedOnceIncidentKeys.remove(key)
            lastNotificationTimes.removeValue(forKey: key)
            let groupKey = canonicalIncidentGroup(for: key, key: key, title: key)
            activeUrgentIncidentGroups.remove(groupKey)
            lastGroupNotificationTimes.removeValue(forKey: groupKey)
        } else {
            firedOnceIncidentKeys.removeAll()
            activeUrgentIncidentGroups.removeAll()
            lastNotificationTimes.removeAll()
            lastGroupNotificationTimes.removeAll()
        }
    }
    
    func clearAllDeliveredAndPendingNotifications() {
        stopContinuousSOSRingtone(clearIncidentKey: true)
        lastNotificationTimes.removeAll()
        lastGroupNotificationTimes.removeAll()
        firedOnceIncidentKeys.removeAll()
        activeUrgentIncidentGroups.removeAll()
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
    }
    
    /// Schedules calendar/time-based reminder notifications when the scheduled day & time arrives
    func scheduleCalendarTimeReminder(
        identifierPrefix: String,
        title: String,
        body: String,
        category: String,
        timeString: String,
        repeatWeekdays: [Int]
    ) {
        requestNotificationPermission()
        removeCalendarTimeReminder(identifierPrefix: identifierPrefix)
        
        let digitsOnly = timeString.components(separatedBy: CharacterSet.decimalDigits.inverted).filter { !$0.isEmpty }
        let hour = digitsOnly.indices.contains(0) ? (Int(digitsOnly[0]) ?? 8) : 8
        let minute = digitsOnly.indices.contains(1) ? (Int(digitsOnly[1]) ?? 0) : 0
        
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.categoryIdentifier = category
        
        if repeatWeekdays.count == 7 || repeatWeekdays.isEmpty {
            var comps = DateComponents()
            comps.hour = min(max(hour, 0), 23)
            comps.minute = min(max(minute, 0), 59)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
            let req = UNNotificationRequest(
                identifier: "\(identifierPrefix)-daily",
                content: content,
                trigger: trigger
            )
            UNUserNotificationCenter.current().add(req)
        } else {
            for weekday in repeatWeekdays {
                var comps = DateComponents()
                comps.weekday = weekday
                comps.hour = min(max(hour, 0), 23)
                comps.minute = min(max(minute, 0), 59)
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
                let req = UNNotificationRequest(
                    identifier: "\(identifierPrefix)-w\(weekday)",
                    content: content,
                    trigger: trigger
                )
                UNUserNotificationCenter.current().add(req)
            }
        }
    }
    
    func removeCalendarTimeReminder(identifierPrefix: String) {
        var ids = ["\(identifierPrefix)-daily"]
        for w in 1...7 {
            ids.append("\(identifierPrefix)-w\(w)")
        }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }
    
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound, .badge])
    }
}

// MARK: - Live Device Location Service (CoreLocation - Tempat Saat Ini)

import CoreLocation

@MainActor
final class EloraLiveLocationService: NSObject, CLLocationManagerDelegate {
    static let shared = EloraLiveLocationService()
    
    private let manager = CLLocationManager()
    var onLocationUpdated: ((LocationSample) -> Void)?
    private(set) var lastMeasuredLocation: LocationSample?
    
    private override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
    }
    
    func requestAndFetchCurrentLocation(completion: ((LocationSample) -> Void)? = nil) {
        if let completion {
            self.onLocationUpdated = completion
        }
        let status = manager.authorizationStatus
        if status == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
        manager.startUpdatingLocation()
        if let loc = manager.location {
            handleCLLocation(loc)
        }
    }
    
    private func handleCLLocation(_ location: CLLocation) {
        manager.stopUpdatingLocation()
        let coord = location.coordinate
        let accuracy = max(location.horizontalAccuracy, 8.0)
        
        let fallbackSample = LocationSample(
            id: UUID(),
            latitude: coord.latitude,
            longitude: coord.longitude,
            accuracyMeters: accuracy,
            addressName: String(format: "Lokasi Saat Ini (%.4f, %.4f)", coord.latitude, coord.longitude),
            timestamp: Date(),
            isDeviceOnline: true,
            source: "core_location"
        )
        self.lastMeasuredLocation = fallbackSample
        self.onLocationUpdated?(fallbackSample)
        
        CLGeocoder().reverseGeocodeLocation(location) { [weak self] placemarks, _ in
            guard let self, let place = placemarks?.first else { return }
            let parts = [place.name, place.subLocality, place.locality, place.administrativeArea]
                .compactMap { $0 }
            guard !parts.isEmpty else { return }
            let resolvedAddress = parts.joined(separator: ", ")
            Task { @MainActor in
                let updatedSample = LocationSample(
                    id: UUID(),
                    latitude: coord.latitude,
                    longitude: coord.longitude,
                    accuracyMeters: accuracy,
                    addressName: resolvedAddress,
                    timestamp: Date(),
                    isDeviceOnline: true,
                    source: "core_location"
                )
                self.lastMeasuredLocation = updatedSample
                self.onLocationUpdated?(updatedSample)
            }
        }
    }
    
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            let status = manager.authorizationStatus
            #if os(macOS)
            let authorized = (status == .authorizedAlways)
            #else
            let authorized = (status == .authorizedWhenInUse || status == .authorizedAlways)
            #endif
            if authorized {
                manager.startUpdatingLocation()
                if let loc = manager.location {
                    self.handleCLLocation(loc)
                }
            }
        }
    }
    
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        Task { @MainActor in
            self.handleCLLocation(latest)
        }
    }
    
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Keep last known location from server if GPS signal is unavailable in simulator
    }
}
