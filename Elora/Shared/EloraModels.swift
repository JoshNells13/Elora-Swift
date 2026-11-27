import Foundation
import CoreLocation

// MARK: - Data Freshness & Source

enum DataFreshness: String, Codable, CaseIterable {
    case fresh = "Terbaru"
    case stale = "Perlu Sinkronisasi (Data Lama)"
    case unavailable = "Tidak Tersedia"
    
    static func evaluate(from date: Date?, staleThresholdMinutes: Double = 15) -> DataFreshness {
        guard let date else { return .unavailable }
        let minutes = Date().timeIntervalSince(date) / 60.0
        return minutes <= staleThresholdMinutes ? .fresh : .stale
    }
}

enum SensorAvailabilityStatus: String, Codable, CaseIterable {
    case supportedAndAuthorized = "Tersedia & Diizinkan"
    case permissionDenied = "Izin Ditolak"
    case hardwareUnsupported = "Sensor Tidak Didukung Perangkat"
    case unvalidated = "Menunggu Sinkronisasi Perangkat"
    
    var erdPermissionStatus: String {
        switch self {
        case .supportedAndAuthorized: return "granted"
        case .permissionDenied: return "denied"
        case .hardwareUnsupported: return "restricted"
        case .unvalidated: return "unknown"
        }
    }
}

// MARK: - ERD 3.1: Users, Care Recipients & Caregiver Relationships

enum CaregiverRole: String, Codable, CaseIterable {
    case primary = "Pendamping Utama"
    case secondary = "Pendamping Pendukung"
    case trustedContact = "Kontak Darurat Lokal"
    case medicalEmergency = "Layanan Medis Darurat"
    
    var erdUserRole: String {
        switch self {
        case .primary, .secondary, .trustedContact:
            return "caregiver"
        case .medicalEmergency:
            return "medical_professional"
        }
    }
}

enum ConsentStatus: String, Codable, CaseIterable {
    case pending = "pending"
    case accepted = "accepted"
    case revoked = "revoked"
    
    var displayLabel: String {
        switch self {
        case .pending: return "Menunggu Persetujuan"
        case .accepted: return "Disetujui"
        case .revoked: return "Dicabut"
        }
    }
}

struct CaregiverUser: Identifiable, Codable, Equatable {
    let id: UUID
    var serverUserId: Int = 0
    var fullName: String
    var email: String
    var phone: String
    var role: CaregiverRole
    var hasActiveRelation: Bool
    var notificationAuthorized: Bool
    var locationAuthorized: Bool
    var healthKitAuthorized: Bool
    var canManageMedication: Bool = true
    var canManageProfile: Bool = true
    var escalationOrder: Int = 1
    var isPrimary: Bool = true
    var consentStatus: ConsentStatus = .accepted
}

struct CaregiverRelationshipItem: Identifiable, Codable, Equatable {
    let id: UUID
    var serverRelationshipId: Int
    var careRecipientId: Int
    var userId: Int
    var caregiverName: String
    var relationship: String
    var escalationOrder: Int
    var isPrimary: Bool
    var canViewLocation: Bool
    var canViewHealth: Bool
    var canManageMedication: Bool
    var canManageProfile: Bool
    var consentStatus: ConsentStatus
}

struct ElderlyProfile: Identifiable, Codable, Equatable {
    let id: UUID
    var serverCareRecipientId: Int = 1
    var fullName: String
    var nickname: String = ""
    var dateOfBirth: Date = Date()
    var gender: String = ""
    var phone: String = ""
    var timezone: String = "Asia/Jakarta"
    var status: String = "active"
    var relationship: String = ""
    var avatarSymbol: String = "person.crop.circle.fill"
    var consentGrantedAt: Date?
    var consentSummary: [String] = []
    var pairingMode: PairingMode = .familySetupUnvalidated
    
    var age: Int {
        let years = Calendar.current.dateComponents([.year], from: dateOfBirth, to: Date()).year ?? 0
        return years
    }
}

// MARK: - Sensor Gerakan Tangan Lansia (Hand Gesture Sensor Triggers)

enum HandGestureTriggerType: String, Codable, CaseIterable, Identifiable {
    case wristShakeSOS = "wrist_shake_sos"
    case doubleClenchAssist = "double_clench_assist"
    case raiseAndTwistHelp = "raise_twist_help"
    case calmWaveCancel = "calm_wave_cancel"
    
    var id: String { rawValue }
    
    var title: String {
        switch self {
        case .wristShakeSOS:
            return "Goyang Pergelangan Cepat 3x (SOS Darurat)"
        case .doubleClenchAssist:
            return "Kepal & Ketuk Tangan 2x (Butuh Bantuan)"
        case .raiseAndTwistHelp:
            return "Angkat & Putar Pergelangan (Panggil Keluarga)"
        case .calmWaveCancel:
            return "Usap/Tahan Pergelangan Tenang (Matikan SOS / Aman)"
        }
    }
    
    var shortLabel: String {
        switch self {
        case .wristShakeSOS: return "Gerakan SOS Darurat"
        case .doubleClenchAssist: return "Gerakan Butuh Bantuan"
        case .raiseAndTwistHelp: return "Gerakan Panggil Keluarga"
        case .calmWaveCancel: return "Gerakan Matikan SOS"
        }
    }
    
    var sensorDescription: String {
        switch self {
        case .wristShakeSOS:
            return "Akselerometer & Giroskop mendeteksi guncangan pergelangan tangan > 2.8G sebanyak 3x berturut-turut."
        case .doubleClenchAssist:
            return "Sensor gerakan mikro mendeteksi kepalan tangan ganda untuk meminta bantuan pendampingan keluarga."
        case .raiseAndTwistHelp:
            return "Giroskop mendeteksi rotasi pergelangan 180° saat tangan diangkat untuk meminta bantuan."
        case .calmWaveCancel:
            return "Gerakan stabil pada pergelangan tangan untuk mematikan dering SOS dan menyatakan kondisi sudah aman."
        }
    }
    
    var icon: String {
        switch self {
        case .wristShakeSOS: return "hand.raised.brakesignal"
        case .doubleClenchAssist: return "hand.tap.fill"
        case .raiseAndTwistHelp: return "hand.wave.fill"
        case .calmWaveCancel: return "hand.thumbsup.fill"
        }
    }
    
    var targetEmergencyLevel: EmergencyLevel? {
        switch self {
        case .wristShakeSOS: return .level3EmergencySOS
        case .doubleClenchAssist, .raiseAndTwistHelp: return .level2UrgentAssistance
        case .calmWaveCancel: return nil
        }
    }
}

enum PairingMode: String, Codable, CaseIterable {
    case familySetupUnvalidated = "Mode Keluarga Apple Watch (Seluler)"
    case companionIPhoneFallback = "Apple Watch + iPhone Pendamping"
    
    var erdValue: String {
        switch self {
        case .familySetupUnvalidated: return "family_setup"
        case .companionIPhoneFallback: return "standard_pairing"
        }
    }
}

struct CaregiverInvitation: Identifiable, Codable, Equatable {
    let id: UUID
    let code: String
    let elderlyName: String
    let inviterName: String
    let role: CaregiverRole
    let expiresAt: Date
    var isAccepted: Bool
}

// MARK: - ERD 3.2: Devices & Device Capabilities

enum ConnectionState: String, Codable, CaseIterable {
    case online = "Terhubung"
    case offline = "Terputus"
    case unknown = "Tidak Tersedia"
    
    var erdValue: String {
        switch self {
        case .online: return "online"
        case .offline: return "offline"
        case .unknown: return "unknown"
        }
    }
}

struct SensorCapability: Identifiable, Codable, Equatable {
    let id: String
    let capabilityKey: String
    let name: String
    let icon: String
    var isSupported: Bool = true
    var status: SensorAvailabilityStatus
    let note: String
    var checkedAt: Date = Date()
    
    init(
        id: String,
        capabilityKey: String? = nil,
        name: String,
        icon: String,
        isSupported: Bool = true,
        status: SensorAvailabilityStatus,
        note: String,
        checkedAt: Date = Date()
    ) {
        self.id = id
        self.capabilityKey = capabilityKey ?? id
        self.name = name
        self.icon = icon
        self.isSupported = isSupported
        self.status = status
        self.note = note
        self.checkedAt = checkedAt
    }
}

struct DeviceStatus: Codable, Equatable {
    var serverDeviceId: Int = 1
    var careRecipientId: Int = 1
    var deviceUuid: String = "7c9d9e7e-4a40-4e4f-9b64-5f5d2a0c7e11"
    var platform: String = "watchos"
    var deviceName: String
    var modelIdentifier: String = "Watch7,3"
    var watchOSVersion: String
    var pairingMode: String = "family_setup"
    var batteryLevel: Int?
    var isCharging: Bool
    var connectionState: ConnectionState
    var lastSeenAt: Date? = Date()
    var lastSyncTime: Date?
    var staleThresholdMinutes: Int
    var isActive: Bool = true
    var capabilities: [SensorCapability]
    
    var isDataStale: Bool {
        guard let lastSyncTime else { return true }
        return Date().timeIntervalSince(lastSyncTime) > Double(staleThresholdMinutes * 60)
    }
    
    var needsChargingReminder: Bool {
        guard let batteryLevel else { return false }
        return batteryLevel <= 25 && !isCharging
    }
}

// MARK: - ERD 3.3: Health Records & Baselines

enum HealthMetricType: String, Codable, CaseIterable, Identifiable {
    case heartRate = "Detak Jantung"
    case spO2 = "Saturasi Oksigen (SpO2)"
    case stressLevel = "Tingkat Stres (HRV)"
    case sleep = "Jam & Durasi Tidur"
    case steps = "Aktivitas Langkah"
    case bloodPressureSystolic = "Tekanan Darah Sistolik"
    case bloodPressureDiastolic = "Tekanan Darah Diastolik"
    case bodyTemperature = "Suhu Tubuh"
    case respiratoryRate = "Laju Pernapasan"
    case fallDetection = "Deteksi Jatuh"
    
    var id: String { rawValue }
    
    var erdMetricKey: String {
        switch self {
        case .heartRate: return "heart_rate"
        case .spO2: return "spo2"
        case .stressLevel: return "stress_level"
        case .sleep: return "sleep_duration"
        case .steps: return "steps"
        case .bloodPressureSystolic: return "blood_pressure_systolic"
        case .bloodPressureDiastolic: return "blood_pressure_diastolic"
        case .bodyTemperature: return "body_temperature"
        case .respiratoryRate: return "respiratory_rate"
        case .fallDetection: return "fall_detection"
        }
    }
    
    var unit: String {
        switch self {
        case .heartRate: return "BPM"
        case .spO2: return "%"
        case .stressLevel: return "skor"
        case .sleep: return "jam"
        case .steps: return "langkah"
        case .bloodPressureSystolic, .bloodPressureDiastolic: return "mmHg"
        case .bodyTemperature: return "°C"
        case .respiratoryRate: return "napas/mnt"
        case .fallDetection: return "kejadian"
        }
    }
    
    var icon: String {
        switch self {
        case .heartRate: return "heart.fill"
        case .spO2: return "lungs.fill"
        case .stressLevel: return "brain.head.profile.fill"
        case .sleep: return "bed.double.fill"
        case .steps: return "figure.walk"
        case .bloodPressureSystolic, .bloodPressureDiastolic: return "waveform.path.ecg.rectangle.fill"
        case .bodyTemperature: return "thermometer.medium"
        case .respiratoryRate: return "wind"
        case .fallDetection: return "figure.fall"
        }
    }
}

struct HealthSample: Identifiable, Codable, Equatable {
    let id: UUID
    let metric: HealthMetricType
    var numericValue: Double?
    var timestamp: Date?
    var receivedAt: Date? = Date()
    var sourceName: String
    var erdSource: String = "watch_app"
    var idempotencyKey: String = "hr-\(UUID().uuidString.prefix(8))"
    var availability: SensorAvailabilityStatus
    var baselineRange: String
    var lowerBound: Double?
    var upperBound: Double?
    var isAnomaly: Bool
    var anomalyReason: String?
    var historicalValues: [Double]
    
    var freshness: DataFreshness {
        guard availability == .supportedAndAuthorized, numericValue != nil else {
            return .unavailable
        }
        return DataFreshness.evaluate(from: timestamp)
    }
    
    var formattedValue: String {
        guard availability == .supportedAndAuthorized, let val = numericValue else {
            return "Tidak Tersedia"
        }
        switch metric {
        case .sleep, .bodyTemperature:
            return String(format: "%.1f", val)
        case .stressLevel:
            let levelText = val <= 40 ? "Tenang" : (val <= 70 ? "Sedang" : "Tinggi")
            return "\(Int(val)) (\(levelText))"
        case .fallDetection:
            return val > 0 ? "Terdeteksi (\(Int(val)))" : "Aman (0)"
        default:
            return String(format: "%.0f", val)
        }
    }
}

// MARK: - ERD 3.3: Location Records, Safe Zones & Journeys

struct LocationSample: Identifiable, Codable, Equatable {
    let id: UUID
    var serverLocationId: Int? = nil
    var latitude: Double
    var longitude: Double
    var accuracyMeters: Double
    var altitudeMeters: Double? = nil
    var speedMps: Double? = nil
    var addressName: String
    var timestamp: Date
    var receivedAt: Date = Date()
    var isDeviceOnline: Bool
    var source: String
    var idempotencyKey: String = "loc-\(UUID().uuidString.prefix(8))"
    
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
    
    var freshness: DataFreshness {
        if !isDeviceOnline { return .stale }
        return DataFreshness.evaluate(from: timestamp, staleThresholdMinutes: 10)
    }
    
    var statusLabel: String {
        if !isDeviceOnline || freshness == .stale {
            return "Lokasi Terakhir Diketahui"
        }
        return "Terbaru"
    }
}

struct SafeZone: Identifiable, Codable, Equatable {
    let id: UUID
    var serverSafeZoneId: Int? = nil
    var careRecipientId: Int = 1
    var name: String
    var latitude: Double
    var longitude: Double
    var radiusMeters: Double
    var isActive: Bool
    var notifyOnExit: Bool
    var notifyOnEnter: Bool
}

struct ActiveJourney: Identifiable, Codable, Equatable {
    let id: UUID
    var serverJourneyId: Int? = nil
    var careRecipientId: Int = 1
    var title: String
    var destinationName: String?
    var startedAt: Date
    var endedAt: Date?
    var startedBy: String
    var status: String = "active"
    var isActive: Bool
}

// MARK: - ERD 3.4: Emergency Events, Escalation Logs & Emergency Contacts

enum EmergencyEventType: String, Codable, CaseIterable {
    case sos = "sos"
    case fallSuspected = "fall_suspected"
    case healthAnomaly = "health_anomaly"
    case manualHelp = "manual_help"
    case unresponsive = "unresponsive"
    
    var displayName: String {
        switch self {
        case .sos: return "Tombol SOS Darurat"
        case .fallSuspected: return "Deteksi Jatuh"
        case .healthAnomaly: return "Anomali Kesehatan"
        case .manualHelp: return "Permintaan Butuh Bantuan"
        case .unresponsive: return "Tidak Merespons"
        }
    }
}

enum EmergencyDetectionMethod: String, Codable, CaseIterable {
    case manual = "manual"
    case deviceEvent = "device_event"
    case personalizedAnomaly = "personalized_anomaly"
    case ruleBased = "rule_based"
}

enum EmergencyLevel: Int, Codable, CaseIterable, Identifiable {
    case level1HealthCheck = 1
    case level2UrgentAssistance = 2
    case level3EmergencySOS = 3
    
    var id: Int { rawValue }
    
    var erdSeverity: String {
        switch self {
        case .level1HealthCheck: return "health_check"
        case .level2UrgentAssistance: return "urgent"
        case .level3EmergencySOS: return "emergency"
        }
    }
    
    var title: String {
        switch self {
        case .level1HealthCheck: return "Level 1 — Pemeriksaan Kondisi"
        case .level2UrgentAssistance: return "Level 2 — Butuh Bantuan"
        case .level3EmergencySOS: return "Level 3 — Darurat SOS"
        }
    }
    
    var shortBadge: String {
        switch self {
        case .level1HealthCheck: return "PEMERIKSAAN"
        case .level2UrgentAssistance: return "BUTUH BANTUAN"
        case .level3EmergencySOS: return "SOS DARURAT"
        }
    }
}

enum EmergencyEventState: String, Codable, CaseIterable {
    case open = "open"
    case acknowledged = "acknowledged"
    case resolved = "resolved"
    case cancelled = "cancelled"
    case expired = "expired"
    
    var displayName: String {
        switch self {
        case .open: return "Menunggu Respons"
        case .acknowledged: return "Sedang Ditangani"
        case .resolved: return "Selesai"
        case .cancelled: return "Dibatalkan"
        case .expired: return "Kedaluwarsa"
        }
    }
}

struct EscalationStep: Identifiable, Codable, Equatable {
    let id: UUID
    var tierOrder: Int
    var role: CaregiverRole
    var contactName: String
    var contactPhone: String = ""
    var channel: String = "push"
    var status: String = "sent"
    var notifiedAt: Date?
    var respondedAt: Date? = nil
    var pushDeliveryFailed: Bool
    var retryCount: Int
    var isCurrentTier: Bool
}

struct EmergencyEvent: Identifiable, Codable, Equatable {
    let id: UUID
    var serverEventId: Int? = nil
    var eventType: EmergencyEventType = .sos
    var detectionMethod: EmergencyDetectionMethod = .manual
    var level: EmergencyLevel
    var triggerTitle: String
    var triggerReason: String
    var triggeredFrom: String
    var createdAt: Date
    var state: EmergencyEventState
    var acknowledgedBy: String?
    var acknowledgedAt: Date?
    var resolvedBy: String?
    var resolvedAt: Date?
    var resolutionNotes: String?
    var lastKnownLocation: LocationSample?
    var escalationChain: [EscalationStep]
    var currentEscalationIndex: Int
    var elderlyRespondedFine: Bool?
}

struct EmergencyReceipt: Codable, Equatable {
    let eventId: UUID
    let serverConfirmedAt: Date
    let isDeliveredToServer: Bool
    let fallbackInstruction: String?
}

// MARK: - ERD 3.5: Medications, Schedules, Intakes & Nutrition

enum MedicationConfirmationStatus: String, Codable, CaseIterable {
    case unconfirmed = "Belum Dikonfirmasi"
    case taken = "Sudah Diminum"
    case skipped = "Dilewati"
    
    var erdStatus: String {
        switch self {
        case .unconfirmed: return "not_confirmed"
        case .taken: return "taken"
        case .skipped: return "skipped"
        }
    }
}

struct MedicationSchedule: Identifiable, Codable, Equatable {
    let id: UUID
    var serverMedicationId: Int = 1
    var serverScheduleId: Int = 1
    var serverIntakeId: Int? = nil
    var medicineName: String
    var dosage: String
    var timeString: String
    var scheduledDate: Date = Date()
    var repeatDays: [Int] = [1, 2, 3, 4, 5, 6, 7]
    var reminderEnabled: Bool = true
    var timeZoneIdentifier: String
    var instructions: String
    var prescribedBy: String
    var remainingStock: Int
    var refillThreshold: Int
    var status: MedicationConfirmationStatus
    var confirmedAt: Date?
    var confirmedBy: String?
    var syncedWithServer: Bool
    var idempotencyKey: String
    
    var needsRefillWarning: Bool {
        remainingStock <= refillThreshold
    }
    
    var needsRefill: Bool {
        remainingStock <= refillThreshold
    }
    
    func isScheduled(for date: Date) -> Bool {
        let cal = Calendar.current
        if repeatDays.count == 7 {
            return true
        }
        let weekday = cal.component(.weekday, from: date)
        if repeatDays.contains(weekday) {
            return true
        }
        return cal.isDate(scheduledDate, inSameDayAs: date)
    }
}

struct MealSchedule: Identifiable, Codable, Equatable {
    let id: UUID
    var serverLogId: Int? = nil
    var mealName: String
    var timeString: String
    var scheduledDate: Date = Date()
    var repeatDays: [Int] = [1, 2, 3, 4, 5, 6, 7]
    var reminderEnabled: Bool = true
    var menuRecommendation: String
    var notes: String = ""
    var isCompleted: Bool
    var confirmedAt: Date?
    
    func isScheduled(for date: Date) -> Bool {
        let cal = Calendar.current
        if repeatDays.count == 7 {
            return true
        }
        let weekday = cal.component(.weekday, from: date)
        if repeatDays.contains(weekday) {
            return true
        }
        return cal.isDate(scheduledDate, inSameDayAs: date)
    }
}

struct VerifiedNutritionGuide: Identifiable, Codable, Equatable {
    let id: UUID
    var serverGuidelineId: Int = 1
    let title: String
    let category: String
    let recommendationText: String
    let verifiedByAuthority: String
    let verifiedDate: Date
    let restrictionNotes: String
}

enum FoodScanEvaluation: String, Codable, CaseIterable {
    case aligned = "Sesuai Panduan Tercatat"
    case needsAttention = "Perlu Perhatian"
    case needsConfirmation = "Perlu Dikonfirmasi"
    
    var erdReviewStatus: String {
        switch self {
        case .aligned: return "within_recorded_guidance"
        case .needsAttention: return "attention"
        case .needsConfirmation: return "needs_confirmation"
        }
    }
}

struct ScannedFoodItem: Identifiable, Codable, Equatable {
    let id: UUID
    let productName: String
    let scannedTextSummary: String
    let sodiumMg: Int?
    let sugarGrams: Double?
    let evaluation: FoodScanEvaluation
    let evaluationReason: String
    let scannedAt: Date
}

struct NutritionLogEntry: Identifiable, Codable, Equatable {
    let id: UUID
    var serverLogId: Int? = nil
    let mealType: String
    let description: String
    let reviewStatus: String
    let loggedAt: Date
    let waterGlasses: Int
}

// MARK: - ERD 3.4 & 3.6: Medical Profiles, Conditions, Allergies, Emergency Contacts & Audit Logs

enum MedicalIDAccessMode: String, Codable, CaseIterable {
    case familyAccess = "Mode Keluarga (Lengkap)"
    case emergencyAccess = "Mode Darurat (Ringkas & Diaudit)"
}

struct EmergencyAuditLog: Identifiable, Codable, Equatable {
    let id: UUID
    let accessedBy: String
    let accessedAt: Date
    let reason: String
}

/// ERD 3.6: `medical_allergies`
struct MedicalAllergyItem: Identifiable, Codable, Equatable {
    let id: UUID
    var serverId: Int? = nil
    var substance: String
    var reaction: String
    var severityNote: String
    
    var formattedSummary: String {
        var parts = [substance]
        if !reaction.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            parts.append("(\(reaction))")
        }
        if !severityNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            parts.append("- \(severityNote)")
        }
        return parts.joined(separator: " ")
    }
}

/// ERD 3.6: `medical_conditions`
struct MedicalConditionItem: Identifiable, Codable, Equatable {
    let id: UUID
    var serverId: Int? = nil
    var name: String
    var notes: String
    var isActive: Bool = true
    
    var formattedSummary: String {
        if notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return name
        }
        return "\(name) (\(notes))"
    }
}

/// ERD 3.4: `emergency_contacts` (Kontak Cadangan: Tetangga, Rumah Sakit, Kerabat)
enum BackupContactCategory: String, Codable, CaseIterable, Identifiable {
    case neighbor = "local_trusted"
    case hospital = "medical"
    case relative = "other"
    
    var id: String { rawValue }
    
    var displayTitle: String {
        switch self {
        case .neighbor: return "Tetangga / Keamanan Lingkungan"
        case .hospital: return "Rumah Sakit / Klinik / Ambulans"
        case .relative: return "Kerabat / Kontak Cadangan"
        }
    }
    
    var shortBadge: String {
        switch self {
        case .neighbor: return "Tetangga"
        case .hospital: return "Rumah Sakit"
        case .relative: return "Cadangan"
        }
    }
    
    var icon: String {
        switch self {
        case .neighbor: return "house.and.flag.fill"
        case .hospital: return "cross.case.fill"
        case .relative: return "person.2.badge.key.fill"
        }
    }
    
    var defaultEscalationTier: Int {
        switch self {
        case .neighbor: return 3
        case .hospital: return 4
        case .relative: return 2
        }
    }
}

struct BackupEmergencyContactItem: Identifiable, Codable, Equatable {
    let id: UUID
    var serverId: Int? = nil
    var name: String
    var phone: String
    var category: BackupContactCategory
    var relationshipOrNote: String
    var addressOrDetail: String
    var escalationOrder: Int
    var isActive: Bool = true
    
    var formattedSummary: String {
        let noteText = relationshipOrNote.isEmpty ? category.shortBadge : relationshipOrNote
        return "\(name) — \(noteText) (\(phone))"
    }
}

struct DigitalMedicalID: Codable, Equatable {
    var serverProfileId: Int = 1
    var careRecipientId: Int = 1
    var fullName: String
    var dateOfBirth: Date = Date()
    var bloodType: String = ""
    var medicalConditions: [String] = []
    var allergies: [String] = []
    var conditionItems: [MedicalConditionItem] = []
    var allergyItems: [MedicalAllergyItem] = []
    var backupContacts: [BackupEmergencyContactItem] = []
    var routineMedications: [String] = []
    var emergencyContacts: [String] = []
    var preferredHospital: String = ""
    var preferredHospitalPhone: String = ""
    var preferredHospitalAddress: String = ""
    var criticalNotes: String = ""
    var primaryDoctorName: String = ""
    var insuranceOrBPJSNumber: String = ""
    var lastUpdated: Date = Date()
    var emergencyAuditLogs: [EmergencyAuditLog] = []
}

// MARK: - ERD 3.6: Notifications & Offline Queue

struct AppNotificationItem: Identifiable, Codable, Equatable {
    let id: UUID
    var serverNotificationId: Int? = nil
    let title: String
    let body: String
    let category: String
    var priority: String = "normal"
    var deliveryStatus: String = "sent"
    let createdAt: Date
    var isRead: Bool
}

struct OfflineSyncQueueItem: Identifiable, Codable, Equatable {
    let id: UUID
    let idempotencyKey: String
    let actionType: String
    let payloadSummary: String
    let createdAt: Date
    var retryCount: Int
    var isSynced: Bool
}
