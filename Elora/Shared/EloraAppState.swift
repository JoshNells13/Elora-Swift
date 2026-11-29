import Foundation
import SwiftUI
import Observation

enum WatchHealthSimulationPreset: String, CaseIterable, Identifiable {
    case normalLive = "Normal (Live Sensor)"
    case morningWalk = "Jalan Pagi (Aktif)"
    case resting = "Istirahat Tenang"
    case tachycardiaHypoxia = "Anomali Jantung & SpO2"
    case highBloodPressure = "Tensi & Stres Tinggi"
    
    var id: String { rawValue }
    
    var shortLabel: String {
        switch self {
        case .normalLive: return "Normal Live"
        case .morningWalk: return "Jalan Pagi"
        case .resting: return "Istirahat"
        case .tachycardiaHypoxia: return "Anomali Vital"
        case .highBloodPressure: return "Tensi Tinggi"
        }
    }
    
    var icon: String {
        switch self {
        case .normalLive: return "waveform.path.ecg"
        case .morningWalk: return "figure.walk"
        case .resting: return "bed.double.fill"
        case .tachycardiaHypoxia: return "exclamationmark.heart.fill"
        case .highBloodPressure: return "heart.text.square.fill"
        }
    }
    
    var subtitle: String {
        switch self {
        case .normalLive:
            return "Detak jantung 71–80 BPM, SpO2 97–99%, Stres 24–38"
        case .morningWalk:
            return "Detak jantung 92–104 BPM, langkah bertambah aktif"
        case .resting:
            return "Detak jantung 61–67 BPM, SpO2 98–99%, Stres 15–24"
        case .tachycardiaHypoxia:
            return "Detak jantung 116–124 BPM, SpO2 90–92% (Memicu Peringatan)"
        case .highBloodPressure:
            return "Tensi 146/93 mmHg, Stres HRV 76–82 (Memicu Peringatan)"
        }
    }
}

struct SharedWatchBridgePayload {
    var isPaired: Bool
    var code: String?
    var presetRaw: String?
    var heartRate: Int?
    var spO2: Int?
    var stressScore: Int?
    var sleepHours: Double?
    var steps: Int?
    var systolic: Int?
    var diastolic: Int?
    var temperature: Double?
    var respiratoryRate: Int?
    var fallDetected: Bool?
    var fallTimestamp: TimeInterval?
    var sosTimestamp: TimeInterval?
    var needAssistanceTimestamp: TimeInterval?
    var clearEmergencyTimestamp: TimeInterval?
    var handGestureRaw: String?
    var handGestureTimestamp: TimeInterval?
    var latitude: Double?
    var longitude: Double?
    var addressName: String?
    var activeJourneyDestination: String?
    var endJourneyTimestamp: TimeInterval?
    var updatedAt: TimeInterval
}

struct WalkingWaypoint: Identifiable, Equatable {
    let id = UUID()
    let stepNumber: Int
    let name: String
    let latitude: Double
    let longitude: Double
    let distanceFromHomeMeters: Int
    let isOutsideSafeZone: Bool
}

enum EloraFeedbackType: Equatable {
    case success
    case error
    case warning
    case info
}

struct EloraUserFeedback: Identifiable, Equatable {
    let id = UUID()
    let type: EloraFeedbackType
    let title: String
    let message: String
}

@MainActor
@Observable
final class EloraAppState {
    // MARK: - API & Backend Configuration (`http://localhost:8000/api/v1`)
    var apiConfig = EloraAPIConfig()
    private var apiClient: EloraBackendAPIClient
    var isConnectedToBackend: Bool = false
    
    // Shared local file in /tmp so iPhone Simulator and Apple Watch Simulator on the same Mac
    // sync pairing state, 6-digit code & live simulated vitals in < 0.3 seconds
    private let sharedWatchSyncFilePath = "/tmp/elora_watch_pairing_sync.json"
    
    // MARK: - Auth & Caregiver State (ERD 3.1: users, care_recipients, caregiver_relationships)
    var isSplashScreenActive: Bool = true
    var isSkeletonLoading: Bool = false
    var isAuthenticated: Bool = false
    var isAuthenticating: Bool = false
    var authErrorMessage: String?
    var isUsingCurrentDeviceLocation: Bool = false
    private var activeAuthTask: Task<Void, Never>? = nil
    
    var currentUser = CaregiverUser(
        id: UUID(),
        serverUserId: 0,
        fullName: "",
        email: "",
        phone: "",
        role: .primary,
        hasActiveRelation: true,
        notificationAuthorized: true,
        locationAuthorized: true,
        healthKitAuthorized: true,
        canManageMedication: true,
        canManageProfile: true,
        escalationOrder: 1,
        isPrimary: true,
        consentStatus: .accepted
    )
    
    var caregiverRelationships: [CaregiverRelationshipItem] = []
    var elderlyProfiles: [ElderlyProfile] = []
    var selectedElderlyIndex: Int = 0
    
    // MARK: - Multi-Caregiver Family Invitation Code & Dual-User Shared Watch State (User 1 & User 2)
    var familyInvitationCode: String = UserDefaults.standard.string(forKey: "elora.family.invitation.code") ?? "ELR-\(Int.random(in: 1000...9999))-KLRG"
    var activeCaregiverSlot: Int = 1 // 1 = User 1 (Pendamping Utama), 2 = User 2 (Pendamping Keluarga / Kode Undangan)
    var user1Name: String = "Budi Santoso"
    var user1Email: String = "caregiver@elora.health"
    var user1Phone: String = "+62 812-3456-7890"
    var user1Relationship: String = "Anak Kandung"
    var user2Name: String = ""
    var user2Email: String = ""
    var user2Phone: String = ""
    var user2Relationship: String = "Saudara Kandung"
    
    var hasConnectedSecondCaregiver: Bool {
        !user2Name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    private var locationHistorySamplingStepCount: Int = 0
    
    var currentElderly: ElderlyProfile? {
        guard currentUser.hasActiveRelation,
              currentUser.consentStatus == .accepted,
              elderlyProfiles.indices.contains(selectedElderlyIndex) else {
            return nil
        }
        return elderlyProfiles[selectedElderlyIndex]
    }
    
    // MARK: - Device Status & Apple Watch Pairing (ERD 3.2: devices & device_capabilities)
    var isWatchPaired: Bool = false
    var currentWatchPairingCode: String = String(format: "%06d", Int.random(in: 100000...999999))
    var watchPairingCodeCountdown: Int = 30
    var watchPairingErrorMessage: String?
    var watchPairingSuccessMessage: String?
    
    // MARK: - Live Apple Watch Health Sensor Simulation (Otomatis Mengalir Saat Jam Tersambung)
    var isLiveHealthSimulationEnabled: Bool = true
    var activeHealthSimulationPreset: WatchHealthSimulationPreset = .normalLive
    var liveSimulatedHeartRate: Int = 74
    var liveSimulatedSpO2: Int = 98
    var liveSimulatedStress: Int = 32
    var liveSimulatedSleep: Double = 7.2
    var liveSimulatedSteps: Int = 3140
    var liveSimulatedSystolic: Int = 122
    var liveSimulatedDiastolic: Int = 78
    var liveSimulatedTemperature: Double = 36.5
    var liveSimulatedRespiratory: Int = 16
    var liveSimulatedFallCountToday: Int = 0
    private var fallCountDate: Date = Date()
    var lastLiveVitalStreamAt: Date = Date()
    
    var deviceStatus = DeviceStatus(
        serverDeviceId: 1,
        careRecipientId: 1,
        deviceUuid: "7c9d9e7e-4a40-4e4f-9b64-5f5d2a0c7e11",
        platform: "watchos",
        deviceName: "Apple Watch Series 9",
        modelIdentifier: "Watch7,3",
        watchOSVersion: "watchOS 11",
        pairingMode: "family_setup",
        batteryLevel: nil,
        isCharging: false,
        connectionState: .offline,
        lastSeenAt: nil,
        lastSyncTime: nil,
        staleThresholdMinutes: 15,
        isActive: false,
        capabilities: []
    )
    
    // MARK: - Health & Anomaly State (ERD 3.3: health_records & health_baselines)
    var healthSamples: [HealthSample] = []
    var simulateAnomalyMode: Bool = false
    var simulateStaleDataMode: Bool = false
    var denySpO2Permission: Bool = false
    var isWatchFallAlertPending: Bool = false
    private var lastHandledWatchFallTimestamp: TimeInterval = 0
    private var lastHandledWatchSOSTimestamp: TimeInterval = 0
    private var lastHandledWatchNeedAssistanceTimestamp: TimeInterval = 0
    private var lastHandledWatchClearEmergencyTimestamp: TimeInterval = 0
    private var lastHandledWatchHandGestureTimestamp: TimeInterval = 0
    private var lastHandledWatchEndJourneyTimestamp: TimeInterval = 0
    private var notifiedServerEmergencyIds: Set<Int> = []
    private var hasCompletedInitialEmergencyFetch: Bool = false
    private var isSyncingWithBackend: Bool = false
    private var inFlightEmergencyTypes: Set<EmergencyEventType> = []
    private var recentEmergencyTriggerTimes: [EmergencyEventType: Date] = [:]
    private var hasNotifiedCurrentGeofenceExit: Bool = false
    private var watchSyncLoopTask: Task<Void, Never>? = nil
    var showingDevConsoleSheet: Bool = false
    var liveSimulatedLatitude: Double = -6.2738
    var liveSimulatedLongitude: Double = 106.7248
    var liveSimulatedAddressName: String = "Rumah Lansia (Bintaro Sektor 7)"
    
    // MARK: - Continuous SOS / Need Assistance Ringtone & Hand Gesture Sensor State
    var isSOSAlarmRinging: Bool = false
    var activeAlarmTitle: String = ""
    var activeAlarmSubtitle: String = ""
    var isHandGestureSensorEnabled: Bool = true
    var lastDetectedHandGesture: HandGestureTriggerType? = nil
    var lastDetectedHandGestureTime: Date? = nil
    
    // MARK: - Live Walking Location Simulation ("Seolah Lagi Jalan")
    var isWalkingSimulationActive: Bool = false
    var currentWalkingWaypointIndex: Int = 0
    private var walkingSimulationTask: Task<Void, Never>? = nil
    /// Keeps elderly profile fields empty (except fullName and relationship) when initialized/reset until edited by user
    var keepElderlyProfileFieldsEmptyUntilEdited: Bool = true
    
    let simulatedWalkingRoute: [WalkingWaypoint] = [
        WalkingWaypoint(stepNumber: 1, name: "Teras Rumah Lansia (Bintaro Sektor 7)", latitude: -6.2738, longitude: 106.7248, distanceFromHomeMeters: 0, isOutsideSafeZone: false),
        WalkingWaypoint(stepNumber: 2, name: "Gerbang Kompleks Bintaro Sektor 7", latitude: -6.2741, longitude: 106.7252, distanceFromHomeMeters: 55, isOutsideSafeZone: false),
        WalkingWaypoint(stepNumber: 3, name: "Jalur Pedestrian Jalan Utama Kompleks", latitude: -6.2745, longitude: 106.7258, distanceFromHomeMeters: 130, isOutsideSafeZone: false),
        WalkingWaypoint(stepNumber: 4, name: "Taman Jogging Pagi Bintaro (Batas Safe Zone)", latitude: -6.2751, longitude: 106.7265, distanceFromHomeMeters: 225, isOutsideSafeZone: false),
        WalkingWaypoint(stepNumber: 5, name: "Minimarket & Apotek (Keluar Area Aman)", latitude: -6.2762, longitude: 106.7278, distanceFromHomeMeters: 410, isOutsideSafeZone: true),
        WalkingWaypoint(stepNumber: 6, name: "Persimpangan Raya Pondok Aren (Di Luar Safe Zone)", latitude: -6.2775, longitude: 106.7292, distanceFromHomeMeters: 620, isOutsideSafeZone: true),
        WalkingWaypoint(stepNumber: 7, name: "Perjalanan Pulang — Taman Kompleks", latitude: -6.2748, longitude: 106.7260, distanceFromHomeMeters: 165, isOutsideSafeZone: false),
        WalkingWaypoint(stepNumber: 8, name: "Kembali Tiba di Rumah Lansia (Aman)", latitude: -6.2738, longitude: 106.7248, distanceFromHomeMeters: 0, isOutsideSafeZone: false)
    ]
    
    // MARK: - Location, Safe Zone & Journey State (ERD 3.3: location_records, safe_zones, journeys)
    var latestLocation: LocationSample?
    var locationHistory: [LocationSample] = []
    var simulateOutsideSafeZone: Bool = false
    var safeZones: [SafeZone] = []
    var activeJourney: ActiveJourney?
    
    // MARK: - Emergency & SOS State (ERD 3.4: emergency_events, escalation_logs, emergency_contacts)
    var emergencyEvents: [EmergencyEvent] = []
    var activeWatchHealthCheckPrompt: EmergencyEvent?
    var lastWatchSOSReceipt: EmergencyReceipt?
    
    var activeEmergencyEvents: [EmergencyEvent] {
        emergencyEvents.filter { $0.state != .resolved && $0.state != .cancelled }
    }
    
    // MARK: - Medication & Hydration State (ERD 3.5: medications, medication_schedules, medication_intakes)
    var medications: [MedicationSchedule] = []
    var dailyWaterGlasses: Int = 0
    var dailyWaterTarget: Int = 8
    var activeWatchVibrationBanner: String?
    
    // MARK: - Meal Schedules & Nutrition (ERD 3.5: nutrition_guidelines & nutrition_logs)
    var mealSchedules: [MealSchedule] = []
    var nutritionGuides: [VerifiedNutritionGuide] = []
    var scannedFoods: [ScannedFoodItem] = []
    var nutritionLogs: [NutritionLogEntry] = []
    
    // MARK: - Digital Medical ID (ERD 3.6: medical_profiles, medical_conditions, medical_allergies, audit_logs)
    var medicalIDAccessMode: MedicalIDAccessMode = .familyAccess
    var medicalID = DigitalMedicalID(
        serverProfileId: 0,
        careRecipientId: 0,
        fullName: "",
        dateOfBirth: Date(),
        bloodType: "",
        medicalConditions: [],
        allergies: [],
        routineMedications: [],
        emergencyContacts: [],
        preferredHospital: "",
        preferredHospitalPhone: "",
        preferredHospitalAddress: "",
        criticalNotes: "",
        primaryDoctorName: "",
        insuranceOrBPJSNumber: "",
        lastUpdated: Date(),
        emergencyAuditLogs: []
    )
    
    // MARK: - Notifications & Offline Queue (ERD 3.6: notifications)
    var notifications: [AppNotificationItem] = []
    var offlineQueue: [OfflineSyncQueueItem] = []
    var statusBannerMessage: String?
    var userFeedback: EloraUserFeedback?
    private var feedbackDismissTask: Task<Void, Never>? = nil
    
    func showFeedback(type: EloraFeedbackType, title: String, message: String, autoDismissAfter: Double = 4.5) {
        feedbackDismissTask?.cancel()
        let feedback = EloraUserFeedback(type: type, title: title, message: message)
        withAnimation(.easeInOut(duration: 0.25)) {
            self.userFeedback = feedback
        }
        guard autoDismissAfter > 0 else { return }
        let targetId = feedback.id
        feedbackDismissTask = Task { @MainActor [weak self] in
            let nanos = UInt64(autoDismissAfter * 1_000_000_000)
            try? await Task.sleep(nanoseconds: nanos)
            guard !Task.isCancelled, let self, self.userFeedback?.id == targetId else { return }
            withAnimation(.easeInOut(duration: 0.25)) {
                self.userFeedback = nil
            }
        }
    }
    
    // MARK: - Initialization (Connected Directly to Live Backend Server)
    init(apiClient: EloraBackendAPIClient? = nil) {
        let resolvedClient = apiClient ?? .shared
        self.apiClient = resolvedClient
        self.apiConfig = resolvedClient.config
        EloraNotificationAndHapticService.shared.onAlarmStateChanged = { [weak self] ringing in
            guard let self else { return }
            self.isSOSAlarmRinging = ringing
            self.activeAlarmTitle = EloraNotificationAndHapticService.shared.activeAlarmTitle
            self.activeAlarmSubtitle = EloraNotificationAndHapticService.shared.activeAlarmSubtitle
        }
        if let local = readSharedLocalWatchState() {
            self.isWatchPaired = local.isPaired
            if let code = local.code, code.count == 6 {
                self.currentWatchPairingCode = code
            }
            if let presetRaw = local.presetRaw,
               let preset = WatchHealthSimulationPreset(rawValue: presetRaw) {
                self.activeHealthSimulationPreset = preset
            }
            if let hr = local.heartRate { self.liveSimulatedHeartRate = hr }
            if let spo2 = local.spO2 { self.liveSimulatedSpO2 = spo2 }
            if let stress = local.stressScore { self.liveSimulatedStress = stress }
            if let sleep = local.sleepHours { self.liveSimulatedSleep = sleep }
            if let steps = local.steps { self.liveSimulatedSteps = steps }
            if let sys = local.systolic { self.liveSimulatedSystolic = sys }
            if let dia = local.diastolic { self.liveSimulatedDiastolic = dia }
            if let temp = local.temperature { self.liveSimulatedTemperature = temp }
            if let resp = local.respiratoryRate { self.liveSimulatedRespiratory = resp }
            if let lat = local.latitude { self.liveSimulatedLatitude = lat }
            if let lng = local.longitude { self.liveSimulatedLongitude = lng }
            if let addr = local.addressName, !addr.isEmpty { self.liveSimulatedAddressName = addr }
            
            // Seed handled timestamps from existing bridge state so old events never re-trigger notifications on launch
            let nowTs = Date().timeIntervalSince1970
            self.lastHandledWatchFallTimestamp = max(local.fallTimestamp ?? 0, nowTs)
            self.lastHandledWatchSOSTimestamp = max(local.sosTimestamp ?? 0, nowTs)
            self.lastHandledWatchNeedAssistanceTimestamp = max(local.needAssistanceTimestamp ?? 0, nowTs)
            self.lastHandledWatchClearEmergencyTimestamp = max(local.clearEmergencyTimestamp ?? 0, nowTs)
            self.lastHandledWatchHandGestureTimestamp = max(local.handGestureTimestamp ?? 0, nowTs)
            self.lastHandledWatchEndJourneyTimestamp = max(local.endJourneyTimestamp ?? 0, nowTs)
            
            if local.isPaired {
                self.deviceStatus.isActive = true
                self.deviceStatus.connectionState = .online
                self.deviceStatus.batteryLevel = 88
                self.deviceStatus.lastSeenAt = Date()
                self.deviceStatus.lastSyncTime = Date()
                applyLiveSimulatedVitalsToHealthSamples()
                updateAutomaticWatchLocationOnPaired(pushToServer: false)
            } else {
                self.healthSamples = []
                self.latestLocation = nil
                self.locationHistory = []
            }
        } else {
            self.healthSamples = []
            self.latestLocation = nil
            self.locationHistory = []
            let nowTs = Date().timeIntervalSince1970
            self.lastHandledWatchFallTimestamp = nowTs
            self.lastHandledWatchSOSTimestamp = nowTs
            self.lastHandledWatchNeedAssistanceTimestamp = nowTs
            self.lastHandledWatchClearEmergencyTimestamp = nowTs
            self.lastHandledWatchHandGestureTimestamp = nowTs
            self.lastHandledWatchEndJourneyTimestamp = nowTs
        }
        Task {
            EloraNotificationAndHapticService.shared.requestNotificationPermission()
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            withAnimation(.easeInOut(duration: 0.35)) {
                isSplashScreenActive = false
            }
        }
        startWatchPairingCodeRotationLoop()
    }
    
    // MARK: - Cross-Simulator Instant Bridge (/tmp/elora_watch_pairing_sync.json)
    
    private func readSharedLocalWatchState() -> SharedWatchBridgePayload? {
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: sharedWatchSyncFilePath)),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let isPaired = json["isPaired"] as? Bool else {
            return nil
        }
        return SharedWatchBridgePayload(
            isPaired: isPaired,
            code: json["code"] as? String,
            presetRaw: json["presetRaw"] as? String,
            heartRate: json["heartRate"] as? Int,
            spO2: json["spO2"] as? Int,
            stressScore: json["stressScore"] as? Int,
            sleepHours: json["sleepHours"] as? Double,
            steps: json["steps"] as? Int,
            systolic: json["systolic"] as? Int,
            diastolic: json["diastolic"] as? Int,
            temperature: json["temperature"] as? Double,
            respiratoryRate: json["respiratoryRate"] as? Int,
            fallDetected: json["fallDetected"] as? Bool,
            fallTimestamp: json["fallTimestamp"] as? TimeInterval,
            sosTimestamp: json["sosTimestamp"] as? TimeInterval,
            needAssistanceTimestamp: json["needAssistanceTimestamp"] as? TimeInterval,
            clearEmergencyTimestamp: json["clearEmergencyTimestamp"] as? TimeInterval,
            handGestureRaw: json["handGestureRaw"] as? String,
            handGestureTimestamp: json["handGestureTimestamp"] as? TimeInterval,
            latitude: json["latitude"] as? Double,
            longitude: json["longitude"] as? Double,
            addressName: json["addressName"] as? String,
            activeJourneyDestination: json["activeJourneyDestination"] as? String,
            endJourneyTimestamp: json["endJourneyTimestamp"] as? TimeInterval,
            updatedAt: (json["updatedAt"] as? TimeInterval) ?? Date().timeIntervalSince1970
        )
    }
    
    private func writeSharedLocalWatchState(
        isPaired: Bool,
        code: String?,
        fallDetected: Bool? = nil,
        fallTimestamp: TimeInterval? = nil,
        sosTimestamp: TimeInterval? = nil,
        needAssistanceTimestamp: TimeInterval? = nil,
        clearEmergencyTimestamp: TimeInterval? = nil,
        handGestureRaw: String? = nil,
        handGestureTimestamp: TimeInterval? = nil,
        endJourneyTimestamp: TimeInterval? = nil
    ) {
        let existing = readSharedLocalWatchState()
        let currentFallVal = fallDetected ?? existing?.fallDetected ?? ((healthSamples.first(where: { $0.metric == .fallDetection })?.numericValue ?? 0) > 0)
        var payload: [String: Any] = [
            "isPaired": isPaired,
            "presetRaw": activeHealthSimulationPreset.rawValue,
            "heartRate": liveSimulatedHeartRate,
            "spO2": liveSimulatedSpO2,
            "stressScore": liveSimulatedStress,
            "sleepHours": liveSimulatedSleep,
            "steps": liveSimulatedSteps,
            "systolic": liveSimulatedSystolic,
            "diastolic": liveSimulatedDiastolic,
            "temperature": liveSimulatedTemperature,
            "respiratoryRate": liveSimulatedRespiratory,
            "fallDetected": currentFallVal,
            "latitude": latestLocation?.latitude ?? liveSimulatedLatitude,
            "longitude": latestLocation?.longitude ?? liveSimulatedLongitude,
            "addressName": latestLocation?.addressName ?? liveSimulatedAddressName,
            "updatedAt": Date().timeIntervalSince1970
        ]
        if let journey = activeJourney, journey.isActive {
            payload["activeJourneyDestination"] = journey.destinationName ?? journey.title
        }
        if let code {
            payload["code"] = code
        }
        if let fTs = fallTimestamp ?? existing?.fallTimestamp {
            payload["fallTimestamp"] = fTs
        }
        if let sTs = sosTimestamp ?? existing?.sosTimestamp {
            payload["sosTimestamp"] = sTs
        }
        if let naTs = needAssistanceTimestamp ?? existing?.needAssistanceTimestamp {
            payload["needAssistanceTimestamp"] = naTs
        }
        if let ceTs = clearEmergencyTimestamp ?? existing?.clearEmergencyTimestamp {
            payload["clearEmergencyTimestamp"] = ceTs
        }
        if let hgRaw = handGestureRaw ?? existing?.handGestureRaw {
            payload["handGestureRaw"] = hgRaw
        }
        if let hgTs = handGestureTimestamp ?? existing?.handGestureTimestamp {
            payload["handGestureTimestamp"] = hgTs
        }
        if let eTs = endJourneyTimestamp ?? existing?.endJourneyTimestamp {
            payload["endJourneyTimestamp"] = eTs
        }
        let filePath = sharedWatchSyncFilePath
        if let data = try? JSONSerialization.data(withJSONObject: payload) {
            DispatchQueue.global(qos: .utility).async {
                try? data.write(to: URL(fileURLWithPath: filePath), options: .atomic)
            }
        }
    }
    
    // MARK: - Live Apple Watch Health Sensor Simulation Engine
    
    func ensureDefaultHealthSamplesInitialized() {
        guard healthSamples.isEmpty else { return }
        let now = Date()
        var initialSamples: [HealthSample] = []
        for metricType in HealthMetricType.allCases {
            let (baselineText, lower, upper, defaultVal, hist): (String, Double, Double, Double, [Double]) = {
                switch metricType {
                case .heartRate:
                    return ("60 – 90 BPM", 60, 90, Double(liveSimulatedHeartRate), [72, 74, 73, 75, 74])
                case .spO2:
                    return ("95% – 100%", 95, 100, Double(liveSimulatedSpO2), [98, 97, 98, 99, 98])
                case .stressLevel:
                    return ("10 – 50 (Tenang–Normal)", 10, 50, Double(liveSimulatedStress), [28, 30, 32, 31, 32])
                case .sleep:
                    return ("6.5 – 8.0 jam", 6.5, 8.0, liveSimulatedSleep, [7.0, 7.3, 7.1, 7.2])
                case .steps:
                    return ("2.000 – 5.000 langkah", 2000, 5000, Double(liveSimulatedSteps), [2800, 2950, 3100, Double(liveSimulatedSteps)])
                case .bloodPressureSystolic:
                    return ("110 – 135 mmHg", 110, 135, Double(liveSimulatedSystolic), [120, 122, 121, 122])
                case .bloodPressureDiastolic:
                    return ("70 – 85 mmHg", 70, 85, Double(liveSimulatedDiastolic), [78, 79, 77, 78])
                case .bodyTemperature:
                    return ("36.1 – 37.2 °C", 36.1, 37.2, liveSimulatedTemperature, [36.4, 36.5, 36.5, 36.5])
                case .respiratoryRate:
                    return ("12 – 20 napas/mnt", 12, 20, Double(liveSimulatedRespiratory), [15, 16, 16, 16])
                case .fallDetection:
                    return ("0 kejadian", 0, 0, 0, [0, 0, 0])
                }
            }()
            initialSamples.append(
                HealthSample(
                    id: UUID(),
                    metric: metricType,
                    numericValue: defaultVal,
                    timestamp: now,
                    receivedAt: now,
                    sourceName: "Apple Watch Series 9 • Sensor Live",
                    erdSource: "watch_app",
                    idempotencyKey: "\(metricType.erdMetricKey)-\(Int(now.timeIntervalSince1970))",
                    availability: .supportedAndAuthorized,
                    baselineRange: baselineText,
                    lowerBound: lower,
                    upperBound: upper,
                    isAnomaly: false,
                    anomalyReason: nil,
                    historicalValues: hist
                )
            )
        }
        healthSamples = initialSamples
    }
    
    /// Menghasilkan fluktuasi mikro realistis layaknya sensor optik Apple Watch asli setiap 3 detik saat tersambung
    func stepLiveSimulatedVitalsTick(pushToServer: Bool = false) {
        guard isWatchPaired, isLiveHealthSimulationEnabled, !apiConfig.simulateWatchOffline else { return }
        
        switch activeHealthSimulationPreset {
        case .normalLive:
            liveSimulatedHeartRate = clamp(liveSimulatedHeartRate + Int.random(in: -2...2), min: 71, max: 81)
            liveSimulatedSpO2 = clamp(liveSimulatedSpO2 + Int.random(in: -1...1), min: 97, max: 99)
            liveSimulatedStress = clamp(liveSimulatedStress + Int.random(in: -2...2), min: 24, max: 38)
            liveSimulatedSteps += Int.random(in: 1...4)
            liveSimulatedSystolic = clamp(liveSimulatedSystolic + Int.random(in: -1...1), min: 118, max: 126)
            liveSimulatedDiastolic = clamp(liveSimulatedDiastolic + Int.random(in: -1...1), min: 76, max: 82)
            liveSimulatedTemperature = clampDouble(liveSimulatedTemperature + Double.random(in: -0.05...0.05), min: 36.4, max: 36.7)
            liveSimulatedRespiratory = clamp(liveSimulatedRespiratory + Int.random(in: -1...1), min: 15, max: 18)
            
        case .morningWalk:
            liveSimulatedHeartRate = clamp(liveSimulatedHeartRate + Int.random(in: -2...3), min: 92, max: 105)
            liveSimulatedSpO2 = clamp(liveSimulatedSpO2 + Int.random(in: -1...1), min: 96, max: 99)
            liveSimulatedStress = clamp(liveSimulatedStress + Int.random(in: -2...2), min: 36, max: 48)
            liveSimulatedSteps += Int.random(in: 7...15)
            liveSimulatedSystolic = clamp(liveSimulatedSystolic + Int.random(in: -1...2), min: 126, max: 134)
            liveSimulatedDiastolic = clamp(liveSimulatedDiastolic + Int.random(in: -1...1), min: 80, max: 85)
            liveSimulatedTemperature = clampDouble(liveSimulatedTemperature + Double.random(in: -0.04...0.06), min: 36.6, max: 37.0)
            liveSimulatedRespiratory = clamp(liveSimulatedRespiratory + Int.random(in: -1...1), min: 18, max: 20)
            
        case .resting:
            liveSimulatedHeartRate = clamp(liveSimulatedHeartRate + Int.random(in: -1...1), min: 61, max: 67)
            liveSimulatedSpO2 = clamp(liveSimulatedSpO2 + Int.random(in: -1...1), min: 98, max: 99)
            liveSimulatedStress = clamp(liveSimulatedStress + Int.random(in: -1...1), min: 15, max: 24)
            liveSimulatedSystolic = clamp(liveSimulatedSystolic + Int.random(in: -1...1), min: 112, max: 118)
            liveSimulatedDiastolic = clamp(liveSimulatedDiastolic + Int.random(in: -1...1), min: 72, max: 76)
            liveSimulatedTemperature = clampDouble(liveSimulatedTemperature + Double.random(in: -0.03...0.03), min: 36.3, max: 36.5)
            liveSimulatedRespiratory = clamp(liveSimulatedRespiratory + Int.random(in: -1...1), min: 13, max: 15)
            
        case .tachycardiaHypoxia:
            liveSimulatedHeartRate = clamp(liveSimulatedHeartRate + Int.random(in: -2...2), min: 116, max: 125)
            liveSimulatedSpO2 = clamp(liveSimulatedSpO2 + Int.random(in: -1...1), min: 90, max: 92)
            liveSimulatedStress = clamp(liveSimulatedStress + Int.random(in: -2...2), min: 76, max: 85)
            liveSimulatedSystolic = clamp(liveSimulatedSystolic + Int.random(in: -2...2), min: 138, max: 145)
            liveSimulatedDiastolic = clamp(liveSimulatedDiastolic + Int.random(in: -1...1), min: 86, max: 91)
            liveSimulatedTemperature = clampDouble(liveSimulatedTemperature + Double.random(in: -0.05...0.05), min: 36.8, max: 37.3)
            liveSimulatedRespiratory = clamp(liveSimulatedRespiratory + Int.random(in: -1...1), min: 22, max: 25)
            
        case .highBloodPressure:
            liveSimulatedHeartRate = clamp(liveSimulatedHeartRate + Int.random(in: -2...2), min: 94, max: 102)
            liveSimulatedSpO2 = clamp(liveSimulatedSpO2 + Int.random(in: -1...1), min: 95, max: 97)
            liveSimulatedStress = clamp(liveSimulatedStress + Int.random(in: -2...2), min: 75, max: 83)
            liveSimulatedSystolic = clamp(liveSimulatedSystolic + Int.random(in: -2...2), min: 145, max: 154)
            liveSimulatedDiastolic = clamp(liveSimulatedDiastolic + Int.random(in: -1...2), min: 91, max: 96)
            liveSimulatedTemperature = clampDouble(liveSimulatedTemperature + Double.random(in: -0.04...0.04), min: 36.7, max: 37.0)
            liveSimulatedRespiratory = clamp(liveSimulatedRespiratory + Int.random(in: -1...1), min: 19, max: 22)
        }
        
        applyLiveSimulatedVitalsToHealthSamples()
        updateAutomaticWatchLocationOnPaired(pushToServer: pushToServer)
        writeSharedLocalWatchState(isPaired: true, code: nil)
        
        if pushToServer {
            pushLiveSimulatedVitalsToBackend()
        }
    }
    
    /// Mengaktifkan skenario simulasi kesehatan tertentu (baik dari HP maupun dari Apple Watch)
    func applyHealthSimulationPreset(_ preset: WatchHealthSimulationPreset, triggerAlertIfNeeded: Bool = true) {
        withAnimation(.easeInOut(duration: 0.25)) {
            activeHealthSimulationPreset = preset
            isLiveHealthSimulationEnabled = true
            
            switch preset {
            case .normalLive:
                liveSimulatedHeartRate = Int.random(in: 73...77)
                liveSimulatedSpO2 = 98
                liveSimulatedStress = 31
                liveSimulatedSystolic = 122
                liveSimulatedDiastolic = 78
                liveSimulatedTemperature = 36.5
                liveSimulatedRespiratory = 16
                simulateAnomalyMode = false
                
            case .morningWalk:
                liveSimulatedHeartRate = Int.random(in: 95...101)
                liveSimulatedSpO2 = 97
                liveSimulatedStress = 42
                liveSimulatedSteps += 45
                liveSimulatedSystolic = 129
                liveSimulatedDiastolic = 82
                liveSimulatedTemperature = 36.8
                liveSimulatedRespiratory = 19
                simulateAnomalyMode = false
                
            case .resting:
                liveSimulatedHeartRate = Int.random(in: 62...65)
                liveSimulatedSpO2 = 99
                liveSimulatedStress = 18
                liveSimulatedSystolic = 115
                liveSimulatedDiastolic = 74
                liveSimulatedTemperature = 36.4
                liveSimulatedRespiratory = 14
                simulateAnomalyMode = false
                
            case .tachycardiaHypoxia:
                liveSimulatedHeartRate = 119
                liveSimulatedSpO2 = 91
                liveSimulatedStress = 79
                liveSimulatedSystolic = 141
                liveSimulatedDiastolic = 89
                liveSimulatedTemperature = 37.1
                liveSimulatedRespiratory = 23
                simulateAnomalyMode = true
                
            case .highBloodPressure:
                liveSimulatedHeartRate = 98
                liveSimulatedSpO2 = 96
                liveSimulatedStress = 78
                liveSimulatedSystolic = 148
                liveSimulatedDiastolic = 94
                liveSimulatedTemperature = 36.8
                liveSimulatedRespiratory = 21
                simulateAnomalyMode = true
            }
            
            applyLiveSimulatedVitalsToHealthSamples()
        }
        
        writeSharedLocalWatchState(isPaired: isWatchPaired, code: isWatchPaired ? nil : currentWatchPairingCode)
        pushLiveSimulatedVitalsToBackend()
        
        if triggerAlertIfNeeded && (preset == .tachycardiaHypoxia || preset == .highBloodPressure) {
            let hr = liveSimulatedHeartRate
            let spo2 = liveSimulatedSpO2
            let sys = liveSimulatedSystolic
            let dia = liveSimulatedDiastolic
            let elderlyName = currentElderly?.fullName ?? "Lansia"
            Task {
                await triggerEmergencyEvent(
                    level: .level1HealthCheck,
                    eventType: .healthAnomaly,
                    detectionMethod: .personalizedAnomaly,
                    title: "Simulasi Anomali Vital (\(hr) BPM • SpO2 \(spo2)%)",
                    reason: "Sensor Apple Watch mendeteksi detak jantung \(hr) BPM, SpO2 \(spo2)%, Tensi \(sys)/\(dia) mmHg pada \(elderlyName). Sinyal pengecekan keluarga.",
                    source: "Simulator Sensor Apple Watch (\(preset.shortLabel))"
                )
            }
        }
    }
    
    private func ensureFallCountIsForToday() {
        if !Calendar.current.isDateInToday(fallCountDate) {
            liveSimulatedFallCountToday = 0
            fallCountDate = Date()
        }
    }
    
    func recordFallIncidentForToday(countDelta: Int = 1) {
        ensureFallCountIsForToday()
        liveSimulatedFallCountToday = max(0, liveSimulatedFallCountToday + countDelta)
        fallCountDate = Date()
        ensureDefaultHealthSamplesInitialized()
        let now = Date()
        let elderlyName = currentElderly?.fullName ?? "Lansia"
        if let fallIdx = healthSamples.firstIndex(where: { $0.metric == .fallDetection }) {
            let newCount = Double(liveSimulatedFallCountToday)
            healthSamples[fallIdx].numericValue = newCount
            healthSamples[fallIdx].timestamp = now
            healthSamples[fallIdx].receivedAt = now
            healthSamples[fallIdx].isAnomaly = liveSimulatedFallCountToday > 0
            healthSamples[fallIdx].anomalyReason = "Sensor gerak Apple Watch mencatat \(liveSimulatedFallCountToday) insiden jatuh hari ini pada \(elderlyName)."
            var history = healthSamples[fallIdx].historicalValues
            history.append(newCount)
            if history.count > 12 {
                history.removeFirst(history.count - 12)
            }
            healthSamples[fallIdx].historicalValues = history
        }
    }
    
    func applyLiveSimulatedVitalsToHealthSamples() {
        ensureDefaultHealthSamplesInitialized()
        ensureFallCountIsForToday()
        let now = Date()
        lastLiveVitalStreamAt = now
        deviceStatus.lastSyncTime = now
        deviceStatus.lastSeenAt = now
        let recipientName = currentElderly?.fullName ?? "Lansia"
        let hasOpenFallEmergency = activeEmergencyEvents.contains(where: { $0.eventType == .fallSuspected })
        
        for idx in healthSamples.indices {
            let metricType = healthSamples[idx].metric
            let isDenied = (metricType == .spO2 && denySpO2Permission) || !currentUser.healthKitAuthorized
            healthSamples[idx].availability = isDenied ? .permissionDenied : .supportedAndAuthorized
            
            if isDenied {
                healthSamples[idx].numericValue = nil
                healthSamples[idx].isAnomaly = false
                healthSamples[idx].anomalyReason = nil
                continue
            }
            
            let newVal: Double = {
                switch metricType {
                case .heartRate: return Double(liveSimulatedHeartRate)
                case .spO2: return Double(liveSimulatedSpO2)
                case .stressLevel: return Double(liveSimulatedStress)
                case .sleep: return liveSimulatedSleep
                case .steps: return Double(liveSimulatedSteps)
                case .bloodPressureSystolic: return Double(liveSimulatedSystolic)
                case .bloodPressureDiastolic: return Double(liveSimulatedDiastolic)
                case .bodyTemperature: return (liveSimulatedTemperature * 10).rounded() / 10
                case .respiratoryRate: return Double(liveSimulatedRespiratory)
                case .fallDetection:
                    let existing = Int(healthSamples[idx].numericValue ?? 0)
                    let resolved = max(liveSimulatedFallCountToday, existing)
                    liveSimulatedFallCountToday = resolved
                    return Double(resolved)
                }
            }()
            
            healthSamples[idx].numericValue = newVal
            healthSamples[idx].timestamp = (simulateStaleDataMode || deviceStatus.connectionState == .offline) ? now.addingTimeInterval(-7200) : now
            healthSamples[idx].receivedAt = now
            healthSamples[idx].sourceName = "Apple Watch Series 9 • Live Stream (\(activeHealthSimulationPreset.shortLabel))"
            
            // Append to rolling historical sparkline values (keep last 12 readings)
            if metricType != .fallDetection {
                var history = healthSamples[idx].historicalValues
                history.append(newVal)
                if history.count > 12 {
                    history.removeFirst(history.count - 12)
                }
                healthSamples[idx].historicalValues = history
            }
            
            let lower = healthSamples[idx].lowerBound ?? 0
            let upper = healthSamples[idx].upperBound ?? 999
            let baselineText = healthSamples[idx].baselineRange
            
            let isAnomaly: Bool = {
                switch metricType {
                case .heartRate, .bloodPressureSystolic, .bloodPressureDiastolic, .bodyTemperature, .respiratoryRate:
                    return newVal < lower || newVal > upper
                case .spO2:
                    return newVal < lower
                case .stressLevel:
                    return newVal > 70
                case .fallDetection:
                    return hasOpenFallEmergency || (newVal > 0 && healthSamples[idx].isAnomaly)
                default:
                    return false
                }
            }()
            
            healthSamples[idx].isAnomaly = isAnomaly
            if isAnomaly {
                switch metricType {
                case .heartRate:
                    healthSamples[idx].anomalyReason = "Detak jantung (\(Int(newVal)) BPM) di luar rentang baseline \(recipientName) (\(baselineText)). Sinyal pengecekan, bukan diagnosis medis."
                case .spO2:
                    healthSamples[idx].anomalyReason = "Saturasi oksigen (\(Int(newVal))%) di bawah rentang normal (\(baselineText)). Sinyal pengecekan, bukan diagnosis medis."
                case .stressLevel:
                    healthSamples[idx].anomalyReason = "Tingkat stres HRV (\(Int(newVal))) meningkat di atas rentang harian (\(baselineText)). Sinyal pengecekan keluarga."
                case .bloodPressureSystolic, .bloodPressureDiastolic:
                    healthSamples[idx].anomalyReason = "Tekanan darah (\(Int(newVal)) mmHg) di luar rentang baseline (\(baselineText))."
                case .bodyTemperature:
                    healthSamples[idx].anomalyReason = "Suhu tubuh (\(String(format: "%.1f", newVal)) °C) di luar rentang normal (\(baselineText))."
                case .respiratoryRate:
                    healthSamples[idx].anomalyReason = "Laju pernapasan (\(Int(newVal)) napas/mnt) di luar rentang normal (\(baselineText))."
                case .fallDetection:
                    healthSamples[idx].anomalyReason = "Sensor Apple Watch mencatat insiden deteksi jatuh."
                default:
                    healthSamples[idx].anomalyReason = nil
                }
            } else {
                healthSamples[idx].anomalyReason = nil
            }
        }
    }
    
    private func pushLiveSimulatedVitalsToBackend() {
        guard isWatchPaired, !apiConfig.simulateNetworkFailure, !apiConfig.simulateWatchOffline else { return }
        let now = Date()
        let isoNow = EloraBackendAPIClient.isoString(from: now)
        let ts = Int(now.timeIntervalSince1970)
        let suffix = UUID().uuidString.prefix(4)
        
        let items: [BackendHealthSampleSyncItemDTO] = [
            BackendHealthSampleSyncItemDTO(
                idempotency_key: "sim-hr-\(ts)-\(suffix)",
                metric: "heart_rate",
                value: Double(liveSimulatedHeartRate),
                unit: "bpm",
                measured_at: isoNow,
                source: "watch_app"
            ),
            BackendHealthSampleSyncItemDTO(
                idempotency_key: "sim-spo2-\(ts)-\(suffix)",
                metric: "spo2",
                value: Double(liveSimulatedSpO2),
                unit: "%",
                measured_at: isoNow,
                source: "watch_app"
            ),
            BackendHealthSampleSyncItemDTO(
                idempotency_key: "sim-stress-\(ts)-\(suffix)",
                metric: "stress_level",
                value: Double(liveSimulatedStress),
                unit: "skor",
                measured_at: isoNow,
                source: "watch_app"
            ),
            BackendHealthSampleSyncItemDTO(
                idempotency_key: "sim-steps-\(ts)-\(suffix)",
                metric: "steps",
                value: Double(liveSimulatedSteps),
                unit: "steps",
                measured_at: isoNow,
                source: "watch_app"
            ),
            BackendHealthSampleSyncItemDTO(
                idempotency_key: "sim-sys-\(ts)-\(suffix)",
                metric: "blood_pressure_systolic",
                value: Double(liveSimulatedSystolic),
                unit: "mmHg",
                measured_at: isoNow,
                source: "watch_app"
            ),
            BackendHealthSampleSyncItemDTO(
                idempotency_key: "sim-dia-\(ts)-\(suffix)",
                metric: "blood_pressure_diastolic",
                value: Double(liveSimulatedDiastolic),
                unit: "mmHg",
                measured_at: isoNow,
                source: "watch_app"
            ),
            BackendHealthSampleSyncItemDTO(
                idempotency_key: "sim-temp-\(ts)-\(suffix)",
                metric: "body_temperature",
                value: (liveSimulatedTemperature * 10).rounded() / 10,
                unit: "°C",
                measured_at: isoNow,
                source: "watch_app"
            ),
            BackendHealthSampleSyncItemDTO(
                idempotency_key: "sim-resp-\(ts)-\(suffix)",
                metric: "respiratory_rate",
                value: Double(liveSimulatedRespiratory),
                unit: "napas/mnt",
                measured_at: isoNow,
                source: "watch_app"
            )
        ]
        
        let client = apiClient
        Task {
            _ = try? await client.syncHealthSamples(items)
        }
    }
    
    private func clamp(_ value: Int, min lower: Int, max upper: Int) -> Int {
        Swift.max(lower, Swift.min(upper, value))
    }
    
    private func clampDouble(_ value: Double, min lower: Double, max upper: Double) -> Double {
        Swift.max(lower, Swift.min(upper, value))
    }
    
    // MARK: - Apple Watch Pairing & Disconnection Flow (Kode Acak & Berubah-ubah)
    
    private func startWatchPairingCodeRotationLoop() {
        watchSyncLoopTask?.cancel()
        watchSyncLoopTask = Task {
            var tickCounter = 0
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_500_000_000) // Check every 1.5s to keep UI lightweight
                
                #if !os(watchOS)
                // Do not mutate @Observable state or perform disk/network I/O while the user is on the Splash or Login/Register screen!
                if isSplashScreenActive || !isAuthenticated {
                    continue
                }
                #else
                if isSplashScreenActive {
                    continue
                }
                #endif
                
                tickCounter += 1
                
                // 1. Sync with shared local Watch Simulator state every 1.5s
                if let local = readSharedLocalWatchState() {
                    if local.isPaired != self.isWatchPaired {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            self.isWatchPaired = local.isPaired
                            self.deviceStatus.isActive = local.isPaired
                            self.deviceStatus.connectionState = local.isPaired ? .online : .offline
                            if local.isPaired {
                                self.applyLiveSimulatedVitalsToHealthSamples()
                                self.updateAutomaticWatchLocationOnPaired(pushToServer: true)
                            } else {
                                self.stopSimulatedWalkingMovement()
                                self.healthSamples = []
                                self.latestLocation = nil
                                self.locationHistory = []
                            }
                        }
                    }
                    if !local.isPaired, let c = local.code, c.count == 6, c != self.currentWatchPairingCode {
                        self.currentWatchPairingCode = c
                    }
                    // Check if Watch triggered Fall Detection, SOS, or End Journey via shared local bridge!
                    if let fallTs = local.fallTimestamp, fallTs > self.lastHandledWatchFallTimestamp {
                        self.lastHandledWatchFallTimestamp = fallTs
                        if (Date().timeIntervalSince1970 - fallTs) <= 30 {
                            await self.triggerWatchFallDetection(fromWatchBridge: true)
                        }
                    } else if local.fallDetected == false,
                              let fallIdx = self.healthSamples.firstIndex(where: { $0.metric == .fallDetection }),
                              self.healthSamples[fallIdx].isAnomaly,
                              !self.activeEmergencyEvents.contains(where: { $0.eventType == .fallSuspected }) {
                        self.healthSamples[fallIdx].isAnomaly = false
                        self.healthSamples[fallIdx].anomalyReason = nil
                    }
                    
                    if let sosTs = local.sosTimestamp, sosTs > self.lastHandledWatchSOSTimestamp {
                        self.lastHandledWatchSOSTimestamp = sosTs
                        if (Date().timeIntervalSince1970 - sosTs) <= 30 {
                            await self.triggerWatchSOSButton(fromWatchBridge: true)
                        }
                    }
                    
                    if let assistTs = local.needAssistanceTimestamp, assistTs > self.lastHandledWatchNeedAssistanceTimestamp {
                        self.lastHandledWatchNeedAssistanceTimestamp = assistTs
                        if (Date().timeIntervalSince1970 - assistTs) <= 30 {
                            await self.triggerWatchNeedAssistanceButton(source: "ELORA Watch (Tombol Butuh Bantuan)", fromWatchBridge: true)
                        }
                    }
                    
                    if let clearTs = local.clearEmergencyTimestamp, clearTs > self.lastHandledWatchClearEmergencyTimestamp {
                        self.lastHandledWatchClearEmergencyTimestamp = clearTs
                        if (Date().timeIntervalSince1970 - clearTs) <= 30 {
                            self.turnOffActiveEmergency(by: "Lansia (Apple Watch)", broadcastToBridge: false)
                        }
                    }
                    
                    if let gestureTs = local.handGestureTimestamp, gestureTs > self.lastHandledWatchHandGestureTimestamp,
                       let gestureRaw = local.handGestureRaw,
                       let gesture = HandGestureTriggerType(rawValue: gestureRaw) {
                        self.lastHandledWatchHandGestureTimestamp = gestureTs
                        if (Date().timeIntervalSince1970 - gestureTs) <= 30 {
                            await self.triggerHandGestureSensor(gesture, fromWatchBridge: true)
                        }
                    }
                    
                    if let endJourneyTs = local.endJourneyTimestamp, endJourneyTs > self.lastHandledWatchEndJourneyTimestamp {
                        self.lastHandledWatchEndJourneyTimestamp = endJourneyTs
                        if self.activeJourney != nil {
                            self.endActiveJourney(endedBy: "Apple Watch Lansia")
                        }
                    }
                    
                    // If the Apple Watch Simulator changed the health preset or vitals, mirror them immediately on iPhone!
                    if local.isPaired {
                        var didReceiveUpdateFromWatch = false
                        if let presetRaw = local.presetRaw,
                           let preset = WatchHealthSimulationPreset(rawValue: presetRaw),
                           preset != self.activeHealthSimulationPreset {
                            self.activeHealthSimulationPreset = preset
                            didReceiveUpdateFromWatch = true
                        }
                        if let hr = local.heartRate, hr != self.liveSimulatedHeartRate {
                            self.liveSimulatedHeartRate = hr
                            didReceiveUpdateFromWatch = true
                        }
                        if let spo2 = local.spO2, spo2 != self.liveSimulatedSpO2 {
                            self.liveSimulatedSpO2 = spo2
                            didReceiveUpdateFromWatch = true
                        }
                        if let stress = local.stressScore, stress != self.liveSimulatedStress {
                            self.liveSimulatedStress = stress
                            didReceiveUpdateFromWatch = true
                        }
                        if local.fallDetected == true,
                           let fallIdx = self.healthSamples.firstIndex(where: { $0.metric == .fallDetection }),
                           (self.healthSamples[fallIdx].numericValue ?? 0) == 0 {
                            self.healthSamples[fallIdx].numericValue = 1
                            self.healthSamples[fallIdx].isAnomaly = true
                            self.healthSamples[fallIdx].anomalyReason = "Sensor gerak Apple Watch mendeteksi insiden jatuh pada lansia."
                            didReceiveUpdateFromWatch = true
                        }
                        if didReceiveUpdateFromWatch {
                            self.applyLiveSimulatedVitalsToHealthSamples()
                        }
                    }
                }
                
                // 2. Periodically poll Backend API every 18 seconds (12 ticks) ONLY if connected to backend
                if tickCounter % 12 == 0, isAuthenticated, isConnectedToBackend, !apiConfig.bearerToken.isEmpty, !apiConfig.simulateNetworkFailure {
                    await syncWithBackendServer()
                }
                
                // 3. When Watch is paired, automatically stream realistic live vital sensor fluctuations every 4.5 seconds (3 ticks)
                if isWatchPaired && isLiveHealthSimulationEnabled && !apiConfig.simulateWatchOffline {
                    if tickCounter % 3 == 0 {
                        let shouldPushToBackend = isConnectedToBackend && (tickCounter % 12 == 0)
                        stepLiveSimulatedVitalsTick(pushToServer: shouldPushToBackend)
                    }
                }
                
                // 4. When Watch is unpaired, rotate 6-digit pairing code
                if !isWatchPaired {
                    if tickCounter % 4 == 0, isConnectedToBackend, !apiConfig.bearerToken.isEmpty, !apiConfig.simulateNetworkFailure {
                        await syncWatchPairingCodeFromBackendIfNeeded()
                    }
                    if watchPairingCodeCountdown > 1 {
                        watchPairingCodeCountdown -= 1
                    } else {
                        regenerateWatchPairingCode()
                    }
                }
            }
        }
    }
    
    func syncWatchPairingCodeFromBackendIfNeeded() async {
        if let local = readSharedLocalWatchState(), !local.isPaired, let c = local.code, c.count == 6 {
            if c != currentWatchPairingCode {
                currentWatchPairingCode = c
            }
            return
        }
        guard !apiConfig.bearerToken.isEmpty else { return }
        if let devices = try? await apiClient.fetchDevices(careRecipientId: apiConfig.careRecipientId),
           let firstDev = devices.first {
            let modelId = firstDev.model_identifier ?? ""
            if modelId.hasPrefix("PAIR:") {
                let serverCode = String(modelId.dropFirst(5)).trimmingCharacters(in: .whitespacesAndNewlines)
                if serverCode.count == 6, serverCode != currentWatchPairingCode {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        currentWatchPairingCode = serverCode
                        watchPairingCodeCountdown = 30
                    }
                }
            }
        }
    }
    
    func regenerateWatchPairingCode() {
        var nextCode = String(format: "%06d", Int.random(in: 100000...999999))
        while nextCode == currentWatchPairingCode {
            nextCode = String(format: "%06d", Int.random(in: 100000...999999))
        }
        withAnimation(.easeInOut(duration: 0.25)) {
            currentWatchPairingCode = nextCode
            watchPairingCodeCountdown = 30
        }
        writeSharedLocalWatchState(isPaired: false, code: nextCode)
        
        if !isWatchPaired && !apiConfig.bearerToken.isEmpty && !apiConfig.simulateNetworkFailure {
            let client = apiClient
            let recipientId = apiConfig.careRecipientId
            let devName = deviceStatus.deviceName
            let devId = deviceStatus.serverDeviceId
            let batt = deviceStatus.batteryLevel
            Task {
                _ = try? await client.registerDevice(
                    careRecipientId: recipientId,
                    deviceName: devName,
                    modelIdentifier: "PAIR:\(nextCode)",
                    batteryLevel: batt
                )
                try? await client.updateDeviceStatus(deviceId: devId, connectionStatus: "offline", batteryLevel: batt)
            }
        }
    }
    
    @discardableResult
    func pairAppleWatchWithCode(_ inputCode: String) -> Bool {
        let cleanedInput = inputCode
            .components(separatedBy: CharacterSet.decimalDigits.inverted)
            .joined()
        
        guard cleanedInput.count == 6 else {
            let errMsg = "Kode jam harus terdiri dari 6 digit angka (contoh: 123456). Periksa kembali kode di layar Apple Watch."
            watchPairingErrorMessage = errMsg
            watchPairingSuccessMessage = nil
            showFeedback(type: .error, title: "Gagal Menyambungkan Jam", message: errMsg)
            return false
        }
        
        if let local = readSharedLocalWatchState(), !local.isPaired, let bridgeCode = local.code, bridgeCode.count == 6 {
            currentWatchPairingCode = bridgeCode
        }
        
        guard cleanedInput == currentWatchPairingCode else {
            let errMsg = "Kode yang dimasukkan tidak sesuai dengan kode yang tampil di layar Apple Watch. Periksa layar Apple Watch lalu coba lagi."
            watchPairingErrorMessage = errMsg
            watchPairingSuccessMessage = nil
            showFeedback(type: .error, title: "Kode Jam Tidak Sesuai", message: errMsg)
            return false
        }
        
        currentWatchPairingCode = cleanedInput
        watchPairingErrorMessage = nil
        isWatchPaired = true
        isLiveHealthSimulationEnabled = true
        apiConfig.simulateWatchOffline = false
        deviceStatus.isActive = true
        deviceStatus.connectionState = .online
        deviceStatus.modelIdentifier = "Watch7,3"
        deviceStatus.lastSeenAt = Date()
        deviceStatus.lastSyncTime = Date()
        if deviceStatus.batteryLevel == nil {
            deviceStatus.batteryLevel = 88
        }
        statusBannerMessage = nil
        
        // Immediately populate and stream live vitals + automatic Watch GPS location + write to shared local bridge so Watch Simulator switches in < 0.5s!
        applyLiveSimulatedVitalsToHealthSamples()
        updateAutomaticWatchLocationOnPaired(pushToServer: true)
        writeSharedLocalWatchState(isPaired: true, code: nil)
        pushLiveSimulatedVitalsToBackend()
        
        let elderlyName = currentElderly?.fullName ?? "Lansia"
        let successMsg = "Apple Watch \(elderlyName) berhasil tersambung dengan kode \(cleanedInput)! Data kesehatan vital kini mengalir otomatis secara real-time."
        watchPairingSuccessMessage = successMsg
        showFeedback(type: .success, title: "Apple Watch Berhasil Tersambung", message: successMsg)
        activeWatchVibrationBanner = "Tersambung dengan HP Keluarga"
        
        notifications.insert(
            AppNotificationItem(
                id: UUID(),
                title: "Apple Watch Tersambung & Sensor Vital Aktif",
                body: "Perangkat \(deviceStatus.deviceName) telah dipasangkan dengan kode \(cleanedInput). Detak jantung (\(liveSimulatedHeartRate) BPM), SpO2 (\(liveSimulatedSpO2)%), dan tanda vital \(elderlyName) kini tersinkronisasi otomatis.",
                category: "PERANGKAT",
                createdAt: Date(),
                isRead: false
            ),
            at: 0
        )
        if currentUser.notificationAuthorized {
            EloraNotificationAndHapticService.shared.scheduleImmediatePushNotification(
                title: "Apple Watch Tersambung",
                body: "\(deviceStatus.deviceName) untuk \(elderlyName) kini aktif mengalirkan data kesehatan vital ke HP keluarga.",
                category: "DEVICE_PAIRING",
                isUrgent: false,
                deduplicationKey: "device-pairing-success"
            )
        }
        
        let client = apiClient
        let devId = deviceStatus.serverDeviceId
        let recipientId = apiConfig.careRecipientId
        let devName = deviceStatus.deviceName
        let batt = deviceStatus.batteryLevel ?? 88
        Task {
            if client.config.bearerToken.isEmpty {
                if let loginRes = try? await client.login(email: "caregiver@elora.health", password: "password123"),
                   let token = loginRes.resolvedToken {
                    client.config.bearerToken = token
                    await MainActor.run {
                        self.apiConfig.bearerToken = token
                    }
                }
            }
            if let registered = try? await client.registerDevice(
                careRecipientId: recipientId,
                deviceName: devName,
                modelIdentifier: "Watch7,3",
                batteryLevel: batt
            ) {
                let targetId = registered.id ?? devId
                try? await client.updateDeviceStatus(deviceId: targetId, connectionStatus: "online", batteryLevel: batt)
            } else {
                try? await client.updateDeviceStatus(deviceId: devId, connectionStatus: "online", batteryLevel: batt)
            }
        }
        return true
    }
    
    func disconnectAppleWatch() {
        stopSimulatedWalkingMovement()
        isWatchPaired = false
        deviceStatus.isActive = false
        deviceStatus.connectionState = .offline
        deviceStatus.batteryLevel = nil
        deviceStatus.lastSeenAt = nil
        deviceStatus.lastSyncTime = nil
        watchPairingErrorMessage = nil
        watchPairingSuccessMessage = nil
        activeWatchVibrationBanner = nil
        healthSamples = []
        latestLocation = nil
        locationHistory = []
        locationHistorySamplingStepCount = 0
        
        var nextCode = String(format: "%06d", Int.random(in: 100000...999999))
        while nextCode == currentWatchPairingCode {
            nextCode = String(format: "%06d", Int.random(in: 100000...999999))
        }
        currentWatchPairingCode = nextCode
        watchPairingCodeCountdown = 30
        deviceStatus.modelIdentifier = "PAIR:\(nextCode)"
        
        // Immediately notify Watch Simulator via local cross-simulator bridge so Watch switches to unpaired code screen in < 0.5s!
        writeSharedLocalWatchState(isPaired: false, code: nextCode)
        
        let elderlyName = currentElderly?.fullName ?? "Lansia"
        statusBannerMessage = "Koneksi Apple Watch diputuskan. Aliran sensor vital live dihentikan sementara hingga jam disambungkan kembali."
        showFeedback(
            type: .info,
            title: "Koneksi Apple Watch Diputuskan",
            message: "Sambungan ke Apple Watch \(elderlyName) telah diputuskan. Data kesehatan & lokasi jam telah dikosongkan dan kode baru tampil di layar jam."
        )
        
        notifications.insert(
            AppNotificationItem(
                id: UUID(),
                title: "Koneksi Apple Watch Diputuskan",
                body: "Sambungan ke \(deviceStatus.deviceName) milik \(elderlyName) telah diputuskan dari HP. Layar jam kini menampilkan kode penyambungan baru.",
                category: "PERANGKAT",
                createdAt: Date(),
                isRead: false
            ),
            at: 0
        )
        
        let client = apiClient
        let devId = deviceStatus.serverDeviceId
        let recipientId = apiConfig.careRecipientId
        let devName = deviceStatus.deviceName
        let batt = deviceStatus.batteryLevel ?? 88
        Task {
            if client.config.bearerToken.isEmpty {
                if let loginRes = try? await client.login(email: "caregiver@elora.health", password: "password123"),
                   let token = loginRes.resolvedToken {
                    client.config.bearerToken = token
                    await MainActor.run {
                        self.apiConfig.bearerToken = token
                    }
                }
            }
            if let registered = try? await client.registerDevice(
                careRecipientId: recipientId,
                deviceName: devName,
                modelIdentifier: "PAIR:\(nextCode)",
                batteryLevel: batt
            ) {
                let targetId = registered.id ?? devId
                try? await client.updateDeviceStatus(deviceId: targetId, connectionStatus: "offline", batteryLevel: batt)
            } else {
                try? await client.updateDeviceStatus(deviceId: devId, connectionStatus: "offline", batteryLevel: batt)
            }
        }
    }
    
    // MARK: - Current Device Location & Automatic Watch GPS Streaming (Tempat Saat Ini)
    
    func updateAutomaticWatchLocationOnPaired(pushToServer: Bool = false) {
        guard currentUser.locationAuthorized, isWatchPaired else { return }
        let isOnline = (deviceStatus.connectionState == .online && !apiConfig.simulateWatchOffline)
        let now = Date()
        
        // If we already have a location, refresh its timestamp & online state; otherwise initialize at Safe Zone / elderly home
        let baseLat = latestLocation?.latitude ?? safeZones.first?.latitude ?? liveSimulatedLatitude
        let baseLng = latestLocation?.longitude ?? safeZones.first?.longitude ?? liveSimulatedLongitude
        let resolvedAddr = latestLocation?.addressName ?? safeZones.first?.name ?? liveSimulatedAddressName
        
        liveSimulatedLatitude = baseLat
        liveSimulatedLongitude = baseLng
        liveSimulatedAddressName = resolvedAddr
        
        let sample = LocationSample(
            id: latestLocation?.id ?? UUID(),
            serverLocationId: latestLocation?.serverLocationId,
            latitude: baseLat,
            longitude: baseLng,
            accuracyMeters: 7.5,
            addressName: resolvedAddr,
            timestamp: isOnline ? now : now.addingTimeInterval(-1800),
            receivedAt: now,
            isDeviceOnline: isOnline,
            source: "watch_gps_live",
            idempotencyKey: "watch-loc-\(Int(now.timeIntervalSince1970))"
        )
        self.latestLocation = sample
        if locationHistory.isEmpty {
            locationHistory.append(sample)
        }
        
        if pushToServer && isConnectedToBackend && !apiConfig.bearerToken.isEmpty && !apiConfig.simulateNetworkFailure && isOnline {
            let client = apiClient
            let idempKey = "watch-loc-\(Int(now.timeIntervalSince1970))-\(UUID().uuidString.prefix(4))"
            Task {
                _ = try? await client.syncLocation(
                    latitude: baseLat,
                    longitude: baseLng,
                    accuracy: 7.5,
                    idempotencyKey: idempKey
                )
            }
        }
    }
    
    func simulateLocationPreset(name: String, latitude: Double, longitude: Double, isOutsideSafeZone: Bool = false, recordInHistory: Bool = true) {
        guard currentUser.locationAuthorized, isWatchPaired else { return }
        let now = Date()
        liveSimulatedLatitude = latitude
        liveSimulatedLongitude = longitude
        liveSimulatedAddressName = name
        simulateOutsideSafeZone = isOutsideSafeZone
        
        let sample = LocationSample(
            id: UUID(),
            latitude: latitude,
            longitude: longitude,
            accuracyMeters: 6.5,
            addressName: name,
            timestamp: now,
            receivedAt: now,
            isDeviceOnline: true,
            source: "watch_gps_live",
            idempotencyKey: "dev-loc-\(Int(now.timeIntervalSince1970))"
        )
        withAnimation(.easeInOut(duration: 0.25)) {
            self.latestLocation = sample
            if recordInHistory {
                self.locationHistory.removeAll(where: { $0.addressName == sample.addressName })
                self.locationHistory.insert(sample, at: 0)
                if self.locationHistory.count > 5 {
                    self.locationHistory = Array(self.locationHistory.prefix(5))
                }
            }
        }
        writeSharedLocalWatchState(isPaired: isWatchPaired, code: isWatchPaired ? nil : currentWatchPairingCode)
        
        if !apiConfig.bearerToken.isEmpty && !apiConfig.simulateNetworkFailure {
            let client = apiClient
            let idempKey = sample.idempotencyKey
            Task {
                _ = try? await client.syncLocation(
                    latitude: latitude,
                    longitude: longitude,
                    accuracy: 6.5,
                    idempotencyKey: idempKey
                )
            }
        }
        
        if isOutsideSafeZone {
            if !hasNotifiedCurrentGeofenceExit {
                hasNotifiedCurrentGeofenceExit = true
                let elderlyName = currentElderly?.fullName ?? "Lansia"
                if currentUser.notificationAuthorized {
                    EloraNotificationAndHapticService.shared.scheduleImmediatePushNotification(
                        title: "Peringatan Area Aman (Geofence)",
                        body: "\(elderlyName) terdeteksi berada di luar radius Area Aman (\(name)).",
                        category: "GEOFENCE_EXIT",
                        isUrgent: true,
                        deduplicationKey: "geofence-exit-active"
                    )
                }
                notifications.insert(
                    AppNotificationItem(
                        id: UUID(),
                        title: "Keluar Area Aman: \(name)",
                        body: "Sensor GPS Apple Watch mendeteksi \(elderlyName) berada di \(name) (di luar radius Area Aman).",
                        category: "LOCATION",
                        priority: "high",
                        createdAt: now,
                        isRead: false
                    ),
                    at: 0
                )
            }
        } else {
            hasNotifiedCurrentGeofenceExit = false
            EloraNotificationAndHapticService.shared.resetIncidentDeduplication(for: "geofence-exit-active")
        }
    }
    
    func requestCurrentDeviceLocation(centerSafeZoneHere: Bool = false) {
        guard currentUser.locationAuthorized, isWatchPaired else { return }
        isUsingCurrentDeviceLocation = true
        EloraLiveLocationService.shared.requestAndFetchCurrentLocation { [weak self] liveSample in
            guard let self, self.currentUser.locationAuthorized, self.isWatchPaired else { return }
            let isOnline = (self.deviceStatus.connectionState == .online && !self.apiConfig.simulateWatchOffline)
            var updatedSample = liveSample
            updatedSample.isDeviceOnline = isOnline
            if !isOnline {
                updatedSample.timestamp = Date().addingTimeInterval(-1800)
            }
            self.latestLocation = updatedSample
            
            if !self.locationHistory.contains(where: { $0.addressName == updatedSample.addressName }) {
                self.locationHistory.insert(updatedSample, at: 0)
                if self.locationHistory.count > 5 {
                    self.locationHistory = Array(self.locationHistory.prefix(5))
                }
            }
            
            if centerSafeZoneHere, !self.safeZones.isEmpty {
                self.safeZones[0].latitude = updatedSample.latitude
                self.safeZones[0].longitude = updatedSample.longitude
                self.safeZones[0].name = "Area Aman Lokasi Saat Ini"
            }
            
            if !self.apiConfig.bearerToken.isEmpty && isOnline {
                let client = self.apiClient
                let idempKey = "loc-\(Int(Date().timeIntervalSince1970))"
                Task {
                    _ = try? await client.syncLocation(
                        latitude: updatedSample.latitude,
                        longitude: updatedSample.longitude,
                        accuracy: updatedSample.accuracyMeters,
                        idempotencyKey: idempKey
                    )
                }
            }
        }
    }
    
    // MARK: - Live Server Authentication & Synchronization (`http://localhost:8000/api/v1`)
    
    /// Generates a new random family invitation code for the existing elderly profile so the family can share it
    func regenerateFamilyInvitationCode(showToast: Bool = true) {
        let suffixes = ["KLRG", "CARE", "FAML", "ELRA", "LNSA"]
        var nextCode = "ELR-\(Int.random(in: 1000...9999))-\(suffixes.randomElement()!)"
        while nextCode == familyInvitationCode {
            nextCode = "ELR-\(Int.random(in: 1000...9999))-\(suffixes.randomElement()!)"
        }
        withAnimation(.easeInOut(duration: 0.25)) {
            familyInvitationCode = nextCode
        }
        UserDefaults.standard.set(nextCode, forKey: "elora.family.invitation.code")
        if showToast {
            showFeedback(
                type: .success,
                title: "Kode Undangan Acak Baru",
                message: "Kode undangan keluarga baru (\(nextCode)) siap dibagikan ke saudara atau anggota keluarga."
            )
        }
    }
    
    /// Ensures Pendamping Utama (and Pendamping Keluarga if connected) are linked to the elderly profile
    func ensureDualCaregiverRelationshipsAndSharedWatch(forcePairWatch: Bool = false) {
        if activeCaregiverSlot == 1, !currentUser.fullName.isEmpty {
            user1Name = currentUser.fullName
            if !currentUser.email.isEmpty { user1Email = currentUser.email }
            if !currentUser.phone.isEmpty { user1Phone = currentUser.phone }
        } else if activeCaregiverSlot == 2, !currentUser.fullName.isEmpty {
            user2Name = currentUser.fullName
            if !currentUser.email.isEmpty { user2Email = currentUser.email }
            if !currentUser.phone.isEmpty { user2Phone = currentUser.phone }
        }
        
        let recipientId = elderlyProfiles.first?.serverCareRecipientId ?? apiConfig.careRecipientId
        let resolvedUser1 = user1Name.isEmpty ? "Budi Santoso" : user1Name
        
        var items: [CaregiverRelationshipItem] = [
            CaregiverRelationshipItem(
                id: UUID(),
                serverRelationshipId: 1,
                careRecipientId: recipientId,
                userId: 1,
                caregiverName: "\(resolvedUser1) (Pendamping Utama)",
                relationship: user1Relationship.isEmpty ? "Anak Kandung" : user1Relationship,
                escalationOrder: 1,
                isPrimary: true,
                canViewLocation: true,
                canViewHealth: true,
                canManageMedication: true,
                canManageProfile: true,
                consentStatus: .accepted
            )
        ]
        
        if hasConnectedSecondCaregiver {
            items.append(
                CaregiverRelationshipItem(
                    id: UUID(),
                    serverRelationshipId: 2,
                    careRecipientId: recipientId,
                    userId: 2,
                    caregiverName: "\(user2Name) (Pendamping Keluarga — Siap Siaga)",
                    relationship: user2Relationship.isEmpty ? "Saudara Kandung" : user2Relationship,
                    escalationOrder: 2,
                    isPrimary: false,
                    canViewLocation: true,
                    canViewHealth: true,
                    canManageMedication: true,
                    canManageProfile: true,
                    consentStatus: .accepted
                )
            )
        }
        
        caregiverRelationships = items
        
        if forcePairWatch && !isWatchPaired {
            isWatchPaired = true
            isLiveHealthSimulationEnabled = true
            apiConfig.simulateWatchOffline = false
            deviceStatus.isActive = true
            deviceStatus.connectionState = .online
            deviceStatus.modelIdentifier = "Watch7,3"
            deviceStatus.lastSeenAt = Date()
            deviceStatus.lastSyncTime = Date()
            if deviceStatus.batteryLevel == nil {
                deviceStatus.batteryLevel = 88
            }
            statusBannerMessage = nil
            applyLiveSimulatedVitalsToHealthSamples()
            updateAutomaticWatchLocationOnPaired(pushToServer: false)
            writeSharedLocalWatchState(isPaired: true, code: nil)
        }
        
        for idx in emergencyEvents.indices where emergencyEvents[idx].state == .open {
            let activeTier = emergencyEvents[idx].currentEscalationIndex
            emergencyEvents[idx].escalationChain = buildEscalationChain(activeIndex: activeTier)
        }
    }
    
    /// Switches the active logged-in caregiver perspective between Pendamping Utama (Urutan #1) and Pendamping Keluarga (Urutan #2)
    func switchActiveCaregiverUser(slot: Int, showToast: Bool = true) {
        if slot == 2 && !hasConnectedSecondCaregiver {
            showFeedback(
                type: .warning,
                title: "Belum Ada Keluarga Terhubung",
                message: "Belum ada anggota keluarga lain yang terhubung. Bagikan atau masukkan kode undangan keluarga terlebih dahulu."
            )
            return
        }
        let targetSlot = (slot == 2) ? 2 : 1
        withAnimation(.easeInOut(duration: 0.25)) {
            activeCaregiverSlot = targetSlot
            if targetSlot == 1 {
                currentUser.fullName = user1Name.isEmpty ? "Budi Santoso" : user1Name
                currentUser.email = user1Email
                currentUser.phone = user1Phone
                currentUser.role = .primary
                currentUser.isPrimary = true
                currentUser.escalationOrder = 1
            } else {
                currentUser.fullName = user2Name
                currentUser.email = user2Email
                currentUser.phone = user2Phone
                currentUser.role = .secondary
                currentUser.isPrimary = false
                currentUser.escalationOrder = 2
            }
            currentUser.hasActiveRelation = true
            currentUser.consentStatus = .accepted
            ensureDualCaregiverRelationshipsAndSharedWatch(forcePairWatch: false)
        }
        if showToast {
            let elderlyTitle = currentElderly?.fullName ?? "Lansia"
            let watchNote = isWatchPaired ? "Tersambung ke Apple Watch \(elderlyTitle)" : "Siap tersambung ke Apple Watch"
            showFeedback(
                type: .info,
                title: "Beralih ke \(currentUser.fullName)",
                message: "Aktif sebagai \(currentUser.role.rawValue) (Urutan Eskalasi #\(targetSlot)) • \(watchNote)."
            )
        }
    }
    
    func cancelActiveAuthentication() {
        activeAuthTask?.cancel()
        activeAuthTask = nil
    }
    
    func performLogin(email: String, password: String) async {
        guard !isAuthenticating else { return }
        authErrorMessage = nil
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPassword = password.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !trimmedEmail.isEmpty else {
            let msg = "Alamat email wajib diisi terlebih dahulu."
            authErrorMessage = msg
            showFeedback(type: .error, title: "Masuk Belum Berhasil", message: msg)
            return
        }
        guard trimmedEmail.contains("@"), trimmedEmail.contains(".") else {
            let msg = "Format alamat email belum valid. Contoh penulisan: nama@email.com"
            authErrorMessage = msg
            showFeedback(type: .error, title: "Masuk Belum Berhasil", message: msg)
            return
        }
        guard !trimmedPassword.isEmpty else {
            let msg = "Kata sandi wajib diisi terlebih dahulu."
            authErrorMessage = msg
            showFeedback(type: .error, title: "Masuk Belum Berhasil", message: msg)
            return
        }
        
        isAuthenticating = true
        let authStartTime = Date()
        EloraAuthDiagnostics.log("1. Authentication started (Login)")
        defer {
            isAuthenticating = false
            activeAuthTask = nil
            EloraAuthDiagnostics.log("8. Loading state completed (Login)", startTime: authStartTime)
        }
        
        apiClient.config = apiConfig
        let client = apiClient
        
        do {
            try Task.checkCancellation()
            let response = try await client.login(email: trimmedEmail, password: password)
            try Task.checkCancellation()
            
            guard let token = response.resolvedToken, !token.isEmpty else {
                EloraAuthDiagnostics.log("7. Authentication failed (Login) - missing token in response", startTime: authStartTime)
                let msg = "Respons autentikasi server belum menyertakan sesi aktif. Silakan coba kembali."
                authErrorMessage = msg
                showFeedback(type: .error, title: "Masuk Belum Berhasil", message: msg)
                return
            }
            
            apiConfig.bearerToken = token
            apiClient.config.bearerToken = token
            isConnectedToBackend = true
            
            let resolvedName: String = {
                if let user = response.user, !user.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    return user.name
                }
                if trimmedEmail.lowercased() == user2Email.lowercased(), !user2Name.isEmpty {
                    return user2Name
                }
                if trimmedEmail.lowercased() == user1Email.lowercased(), !user1Name.isEmpty {
                    return user1Name
                }
                let prefix = trimmedEmail.components(separatedBy: "@").first ?? "Pendamping Keluarga"
                return prefix.replacingOccurrences(of: ".", with: " ").replacingOccurrences(of: "_", with: " ").capitalized
            }()
            
            if let user = response.user {
                currentUser.serverUserId = user.id
                if let phone = user.phone, !phone.isEmpty {
                    currentUser.phone = phone
                }
            }
            currentUser.fullName = resolvedName
            currentUser.email = trimmedEmail
            
            if !user2Email.isEmpty, trimmedEmail.lowercased() == user2Email.lowercased() {
                activeCaregiverSlot = 2
                if currentUser.phone.isEmpty { currentUser.phone = user2Phone }
                currentUser.role = .secondary
                currentUser.isPrimary = false
                currentUser.escalationOrder = 2
                user2Name = resolvedName
            } else {
                activeCaregiverSlot = 1
                user1Name = resolvedName
                user1Email = trimmedEmail
                if currentUser.phone.isEmpty { currentUser.phone = user1Phone }
                currentUser.role = .primary
                currentUser.isPrimary = true
                currentUser.escalationOrder = 1
            }
            currentUser.hasActiveRelation = true
            currentUser.consentStatus = .accepted
            
            keepElderlyProfileFieldsEmptyUntilEdited = true
            if elderlyProfiles.isEmpty {
                elderlyProfiles = [
                    ElderlyProfile(
                        id: UUID(),
                        serverCareRecipientId: 1,
                        fullName: "Opa Sudirman",
                        nickname: "",
                        dateOfBirth: Date(),
                        gender: "",
                        phone: "",
                        timezone: "",
                        status: "active",
                        relationship: activeCaregiverSlot == 2 ? user2Relationship : user1Relationship,
                        avatarSymbol: "person.crop.circle.fill",
                        consentGrantedAt: Date(),
                        consentSummary: [
                            "Tombol SOS Darurat & Butuh Bantuan (Tombol & Sensor Gerakan Tangan)",
                            "Deteksi Kesehatan otomatis (Detak Jantung & SpO2) dan Deteksi Jatuh",
                            "Lokasi terakhir & geofence Safe Zone (Adaptive GPS)",
                            "Digital Medical ID saat kondisi darurat (diaudit di server)"
                        ],
                        pairingMode: .familySetupUnvalidated
                    )
                ]
            }
            
            let localPaired = readSharedLocalWatchState()?.isPaired ?? false
            isWatchPaired = localPaired
            deviceStatus.isActive = localPaired
            deviceStatus.connectionState = localPaired ? .online : .offline
            if !localPaired {
                healthSamples = []
                latestLocation = nil
                locationHistory = []
            }
            ensureDualCaregiverRelationshipsAndSharedWatch(forcePairWatch: false)
            isSkeletonLoading = false
            EloraAuthDiagnostics.log("7. Authentication succeeded (Login)", startTime: authStartTime)
            isAuthenticated = true
            showFeedback(
                type: .success,
                title: "Berhasil Masuk",
                message: "Selamat datang, \(resolvedName)! Data pemantauan keluarga & Apple Watch lansia siap digunakan."
            )
            
            // Defer initial dashboard data sync slightly so the TabView transition finishes at 60 FPS
            // without competing with single-threaded PHP server requests on the main runloop.
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 500_000_000)
                guard let self, self.isAuthenticated else { return }
                await self.refreshAllData()
            }
        } catch is CancellationError {
            EloraAuthDiagnostics.log("7. Authentication failed (Login) - request cancelled", startTime: authStartTime)
            isConnectedToBackend = false
        } catch {
            EloraAuthDiagnostics.log("7. Authentication failed (Login)", startTime: authStartTime)
            isConnectedToBackend = false
            isAuthenticated = false
            let msg = EloraNetworkError.userFriendlyMessage(from: error)
            authErrorMessage = msg
            showFeedback(type: .error, title: "Masuk Belum Berhasil", message: msg)
        }
    }
    
    func performRegister(
        fullName: String,
        email: String,
        phone: String,
        password: String,
        elderlyName: String,
        relationship: String,
        isJoiningExistingElderly: Bool = false,
        invitationCode: String = ""
    ) async {
        guard !isAuthenticating else { return }
        authErrorMessage = nil
        let trimmedName = fullName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPhone = phone.trimmingCharacters(in: .whitespacesAndNewlines)
        let phoneDigits = trimmedPhone.components(separatedBy: CharacterSet.decimalDigits.inverted).joined()
        let trimmedElderly = elderlyName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedRelation = relationship.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedCode = invitationCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        
        guard !trimmedName.isEmpty else {
            let msg = "Nama lengkap pendamping keluarga wajib diisi."
            authErrorMessage = msg
            showFeedback(type: .error, title: "Pendaftaran Belum Lengkap", message: msg)
            return
        }
        guard !trimmedEmail.isEmpty, trimmedEmail.contains("@"), trimmedEmail.contains(".") else {
            let msg = "Masukkan alamat email yang valid (contoh: nama@email.com)."
            authErrorMessage = msg
            showFeedback(type: .error, title: "Pendaftaran Belum Lengkap", message: msg)
            return
        }
        guard phoneDigits.count >= 8 else {
            let msg = "Masukkan nomor telepon atau WhatsApp darurat yang valid (minimal 8 digit)."
            authErrorMessage = msg
            showFeedback(type: .error, title: "Pendaftaran Belum Lengkap", message: msg)
            return
        }
        guard password.count >= 6 else {
            let msg = "Kata sandi minimal 6 karakter agar akun tetap aman."
            authErrorMessage = msg
            showFeedback(type: .error, title: "Pendaftaran Belum Lengkap", message: msg)
            return
        }
        
        if isJoiningExistingElderly {
            guard !trimmedCode.isEmpty, trimmedCode.count >= 4 else {
                let msg = "Masukkan kode undangan keluarga yang didapatkan dari info keluarga yang sudah memiliki lansia."
                authErrorMessage = msg
                showFeedback(type: .error, title: "Kode Undangan Belum Lengkap", message: msg)
                return
            }
        } else {
            guard !trimmedElderly.isEmpty else {
                let msg = "Nama lengkap lansia yang didampingi wajib diisi, atau pilih 'Sudah Punya Lansia'."
                authErrorMessage = msg
                showFeedback(type: .error, title: "Pendaftaran Belum Lengkap", message: msg)
                return
            }
        }
        
        isAuthenticating = true
        let authStartTime = Date()
        EloraAuthDiagnostics.log("1. Authentication started (Register)")
        defer {
            isAuthenticating = false
            activeAuthTask = nil
            EloraAuthDiagnostics.log("8. Loading state completed (Register)", startTime: authStartTime)
        }
        
        apiClient.config = apiConfig
        let client = apiClient
        let existingElderlyFallback = currentElderly?.fullName ?? elderlyProfiles.first?.fullName ?? "Opa Sudirman"
        let elderlyPayload = isJoiningExistingElderly ? existingElderlyFallback : trimmedElderly
        let relationPayload: String = {
            if isJoiningExistingElderly {
                return trimmedRelation.isEmpty ? "Saudara / Keluarga" : trimmedRelation
            }
            return trimmedRelation.isEmpty ? "Anak Kandung" : trimmedRelation
        }()
        
        do {
            try Task.checkCancellation()
            let response = try await client.register(
                name: trimmedName,
                email: trimmedEmail,
                phone: trimmedPhone,
                password: password,
                elderlyName: elderlyPayload,
                relationship: relationPayload
            )
            try Task.checkCancellation()
            
            guard let token = response.resolvedToken, !token.isEmpty else {
                EloraAuthDiagnostics.log("7. Authentication failed (Register) - missing token in response", startTime: authStartTime)
                let msg = "Respons pendaftaran server belum menyertakan sesi aktif. Silakan coba kembali."
                authErrorMessage = msg
                showFeedback(type: .error, title: "Pendaftaran Belum Berhasil", message: msg)
                return
            }
            
            apiConfig.bearerToken = token
            apiClient.config.bearerToken = token
            isConnectedToBackend = true
            if let user = response.user {
                currentUser.serverUserId = user.id
            }
            
            if isJoiningExistingElderly {
                // Mode 2: Family member joins an existing elderly profile via random Family Invitation Code without entering elderlyName
                keepElderlyProfileFieldsEmptyUntilEdited = true
                user2Name = trimmedName
                user2Email = trimmedEmail
                user2Phone = trimmedPhone
                user2Relationship = relationPayload
                activeCaregiverSlot = 2
                
                if elderlyProfiles.isEmpty {
                    elderlyProfiles = [
                        ElderlyProfile(
                            id: UUID(),
                            serverCareRecipientId: 1,
                            fullName: existingElderlyFallback,
                            nickname: "",
                            dateOfBirth: Date(),
                            gender: "",
                            phone: "",
                            timezone: "",
                            status: "active",
                            relationship: user2Relationship,
                            avatarSymbol: "person.crop.circle.fill",
                            consentGrantedAt: Date(),
                            consentSummary: [
                                "Tombol SOS Darurat & Butuh Bantuan (Tombol & Sensor Gerakan Tangan)",
                                "Deteksi Kesehatan otomatis (Detak Jantung & SpO2) dan Deteksi Jatuh",
                                "Lokasi terakhir & geofence Safe Zone (Adaptive GPS)",
                                "Digital Medical ID saat kondisi darurat (diaudit di server)"
                            ],
                            pairingMode: .familySetupUnvalidated
                        )
                    ]
                }
                
                currentUser.fullName = trimmedName
                currentUser.email = trimmedEmail
                currentUser.phone = trimmedPhone
                currentUser.role = .secondary
                currentUser.isPrimary = false
                currentUser.escalationOrder = 2
                currentUser.hasActiveRelation = true
                currentUser.consentStatus = .accepted
                
                // Saat pertama kali Register jangan otomatis terhubung watch-nya
                stopSimulatedWalkingMovement()
                isWatchPaired = false
                deviceStatus.isActive = false
                deviceStatus.connectionState = .offline
                deviceStatus.batteryLevel = nil
                deviceStatus.lastSeenAt = nil
                deviceStatus.lastSyncTime = nil
                healthSamples = []
                latestLocation = nil
                locationHistory = []
                locationHistorySamplingStepCount = 0
                regenerateWatchPairingCode()
                
                ensureDualCaregiverRelationshipsAndSharedWatch(forcePairWatch: false)
                let linkedElderlyName = currentElderly?.fullName ?? existingElderlyFallback
                
                notifications.insert(
                    AppNotificationItem(
                        id: UUID(),
                        title: "Keluarga Terhubung via Kode Undangan (\(trimmedCode))",
                        body: "\(trimmedName) (Pendamping Keluarga • Urutan Eskalasi #2) kini terhubung ke profil \(linkedElderlyName) bersama \(user1Name). Siap menerima pengalihan darurat jika pendamping utama tidak merespons.",
                        category: "CAREGIVER",
                        createdAt: Date(),
                        isRead: false
                    ),
                    at: 0
                )
                
                isSkeletonLoading = false
                EloraAuthDiagnostics.log("7. Authentication succeeded (Register - Invitation Code)", startTime: authStartTime)
                isAuthenticated = true
                
                showFeedback(
                    type: .success,
                    title: "Terhubung dengan Kode Undangan!",
                    message: "Akun \(trimmedName) berhasil terhubung ke profil \(linkedElderlyName) dengan kode \(trimmedCode). Masukkan kode dari layar Apple Watch untuk menyambungkan jam."
                )
                
                Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: 500_000_000)
                    guard let self, self.isAuthenticated else { return }
                    _ = try? await client.acceptCaregiverInvitation(token: trimmedCode)
                    await self.refreshAllData()
                }
            } else {
                // Mode 1: Primary caregiver registers a new elderly profile and gets a random Family Invitation Code to share
                keepElderlyProfileFieldsEmptyUntilEdited = true
                user1Name = trimmedName
                user1Email = trimmedEmail
                user1Phone = trimmedPhone
                user1Relationship = relationPayload
                // Pastikan keluarga terhubung awalnya kosong saat pendaftaran baru
                user2Name = ""
                user2Email = ""
                user2Phone = ""
                user2Relationship = "Saudara Kandung"
                activeCaregiverSlot = 1
                currentUser.fullName = trimmedName
                currentUser.email = trimmedEmail
                currentUser.phone = trimmedPhone
                currentUser.role = .primary
                currentUser.isPrimary = true
                currentUser.escalationOrder = 1
                currentUser.hasActiveRelation = true
                currentUser.consentStatus = .accepted
                elderlyProfiles = [
                    ElderlyProfile(
                        id: UUID(),
                        serverCareRecipientId: 1,
                        fullName: trimmedElderly,
                        nickname: "",
                        dateOfBirth: Date(),
                        gender: "",
                        phone: "",
                        timezone: "",
                        status: "active",
                        relationship: user1Relationship,
                        avatarSymbol: "person.crop.circle.fill",
                        consentGrantedAt: Date(),
                        consentSummary: [
                            "Tombol SOS Darurat & Butuh Bantuan (Tombol & Sensor Gerakan Tangan)",
                            "Deteksi Kesehatan otomatis (Detak Jantung & SpO2) dan Deteksi Jatuh",
                            "Lokasi terakhir & geofence Safe Zone (Adaptive GPS)",
                            "Digital Medical ID saat kondisi darurat (diaudit di server)"
                        ],
                        pairingMode: .familySetupUnvalidated
                    )
                ]
                medicalID = DigitalMedicalID(
                    serverProfileId: 0,
                    careRecipientId: 1,
                    fullName: trimmedElderly,
                    dateOfBirth: Date(),
                    bloodType: "",
                    medicalConditions: [],
                    allergies: [],
                    conditionItems: [],
                    allergyItems: [],
                    backupContacts: [],
                    routineMedications: [],
                    emergencyContacts: [],
                    preferredHospital: "",
                    preferredHospitalPhone: "",
                    preferredHospitalAddress: "",
                    criticalNotes: "",
                    primaryDoctorName: "",
                    insuranceOrBPJSNumber: "",
                    lastUpdated: Date(),
                    emergencyAuditLogs: []
                )
                
                // Saat pertama kali Register jangan otomatis terhubung watch-nya
                stopSimulatedWalkingMovement()
                isWatchPaired = false
                deviceStatus.isActive = false
                deviceStatus.connectionState = .offline
                deviceStatus.batteryLevel = nil
                deviceStatus.lastSeenAt = nil
                deviceStatus.lastSyncTime = nil
                healthSamples = []
                latestLocation = nil
                locationHistory = []
                locationHistorySamplingStepCount = 0
                regenerateWatchPairingCode()
                
                regenerateFamilyInvitationCode(showToast: false)
                ensureDualCaregiverRelationshipsAndSharedWatch(forcePairWatch: false)
                isSkeletonLoading = false
                EloraAuthDiagnostics.log("7. Authentication succeeded (Register - New Elderly)", startTime: authStartTime)
                isAuthenticated = true
                showFeedback(
                    type: .success,
                    title: "Pendaftaran Berhasil (Kode: \(familyInvitationCode))",
                    message: "Akun \(trimmedName) terhubung dengan \(trimmedElderly). Sambungkan Apple Watch dari layar jam & bagikan kode \(familyInvitationCode) ke anggota keluarga."
                )
                
                Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: 500_000_000)
                    guard let self, self.isAuthenticated else { return }
                    await self.refreshAllData()
                }
            }
        } catch is CancellationError {
            EloraAuthDiagnostics.log("7. Authentication failed (Register) - request cancelled", startTime: authStartTime)
            isConnectedToBackend = false
        } catch {
            EloraAuthDiagnostics.log("7. Authentication failed (Register)", startTime: authStartTime)
            isConnectedToBackend = false
            isAuthenticated = false
            let msg = EloraNetworkError.userFriendlyMessage(from: error)
            authErrorMessage = msg
            showFeedback(type: .error, title: "Pendaftaran Belum Berhasil", message: msg)
        }
    }
    
    @discardableResult
    func acceptCaregiverInvitationCode(_ code: String) async -> (success: Bool, message: String) {
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            let msg = "Kode undangan keluarga wajib diisi terlebih dahulu."
            showFeedback(type: .error, title: "Kode Undangan Kosong", message: msg)
            return (false, msg)
        }
        guard trimmed.count >= 4 else {
            let msg = "Kode undangan tidak valid. Masukkan minimal 4 karakter kode dari keluarga."
            showFeedback(type: .error, title: "Kode Undangan Tidak Valid", message: msg)
            return (false, msg)
        }
        if apiConfig.simulateNetworkFailure {
            let msg = "Koneksi internet sedang terputus. Periksa jaringan Anda lalu coba hubungkan kembali."
            showFeedback(type: .error, title: "Gagal Menghubungkan", message: msg)
            return (false, msg)
        }
        
        apiClient.config = apiConfig
        if !apiConfig.bearerToken.isEmpty {
            do {
                try await apiClient.acceptCaregiverInvitation(token: trimmed)
            } catch {
                let msg = EloraNetworkError.userFriendlyMessage(from: error)
                showFeedback(type: .error, title: "Gagal Menghubungkan Profil", message: msg)
                return (false, msg)
            }
        }
        
        if user2Name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            if activeCaregiverSlot == 2 && !currentUser.fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                user2Name = currentUser.fullName
                user2Email = currentUser.email
                user2Phone = currentUser.phone
            } else {
                user2Name = "Siti Rahma"
                user2Email = "siti.keluarga@elora.id"
                user2Phone = "+62 813-7788-9900"
            }
            user2Relationship = "Saudara Kandung"
        }
        
        currentUser.hasActiveRelation = true
        currentUser.consentStatus = .accepted
        ensureDualCaregiverRelationshipsAndSharedWatch(forcePairWatch: false)
        await refreshAllData()
        let okMsg = "Akun keluarga berhasil terhubung ke profil lansia sebagai Pendamping Keluarga (Urutan #2)."
        showFeedback(type: .success, title: "Berhasil Terhubung", message: okMsg)
        return (true, okMsg)
    }
    
    func ensureValidUserAndElderlyProfileLoaded() {
        currentUser.hasActiveRelation = true
        currentUser.consentStatus = .accepted
        
        if currentUser.fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            currentUser.fullName = activeCaregiverSlot == 2
                ? (user2Name.isEmpty ? "Siti Rahma" : user2Name)
                : (user1Name.isEmpty ? "Budi Santoso" : user1Name)
        }
        if currentUser.email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            currentUser.email = activeCaregiverSlot == 2 ? user2Email : user1Email
        }
        if currentUser.phone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            currentUser.phone = activeCaregiverSlot == 2 ? user2Phone : user1Phone
        }
        
        if elderlyProfiles.isEmpty {
            let fallbackName = medicalID.fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? "Opa Sudirman"
                : medicalID.fullName
            elderlyProfiles = [
                ElderlyProfile(
                    id: UUID(),
                    serverCareRecipientId: apiConfig.careRecipientId,
                    fullName: fallbackName,
                    nickname: "",
                    dateOfBirth: Date(),
                    gender: "",
                    phone: "",
                    timezone: "",
                    status: "active",
                    relationship: activeCaregiverSlot == 2 ? user2Relationship : user1Relationship,
                    avatarSymbol: "person.crop.circle.fill",
                    consentGrantedAt: Date(),
                    consentSummary: [
                        "Tombol SOS Darurat & Butuh Bantuan (Tombol & Sensor Gerakan Tangan)",
                        "Deteksi Kesehatan otomatis (Detak Jantung & SpO2) dan Deteksi Jatuh",
                        "Lokasi terakhir & geofence Safe Zone (Adaptive GPS)",
                        "Digital Medical ID saat kondisi darurat (diaudit di server)"
                    ],
                    pairingMode: .familySetupUnvalidated
                )
            ]
            selectedElderlyIndex = 0
        } else if !elderlyProfiles.indices.contains(selectedElderlyIndex) {
            selectedElderlyIndex = 0
        }
        
        if let elderly = currentElderly, medicalID.fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            medicalID.fullName = elderly.fullName
            medicalID.dateOfBirth = elderly.dateOfBirth
        }
        
        if caregiverRelationships.isEmpty {
            ensureDualCaregiverRelationshipsAndSharedWatch(forcePairWatch: false)
        }
    }
    
    func performLogout() {
        let client = apiClient
        Task {
            try? await client.logout()
        }
        apiConfig.bearerToken = ""
        apiClient.config.bearerToken = ""
        isConnectedToBackend = false
        elderlyProfiles = []
        caregiverRelationships = []
        healthSamples = []
        latestLocation = nil
        locationHistory = []
        safeZones = []
        emergencyEvents = []
        medications = []
        nutritionGuides = []
        nutritionLogs = []
        notifications = []
        withAnimation(.easeInOut(duration: 0.25)) {
            isAuthenticated = false
        }
    }
    
    func triggerSkeletonRefresh(showUserFeedback: Bool = false) async {
        withAnimation(.easeInOut(duration: 0.2)) {
            isSkeletonLoading = true
        }
        await refreshAllData()
        withAnimation(.easeInOut(duration: 0.25)) {
            isSkeletonLoading = false
        }
        if showUserFeedback {
            if apiConfig.simulateNetworkFailure {
                showFeedback(
                    type: .warning,
                    title: "Sinkronisasi Tertunda",
                    message: "Koneksi internet sedang terputus. Menampilkan data terakhir yang tersimpan di perangkat."
                )
            } else if isConnectedToBackend {
                showFeedback(
                    type: .success,
                    title: "Data Berhasil Diperbarui",
                    message: "Seluruh data kesehatan, lokasi, jadwal, dan profil lansia telah disinkronkan."
                )
            } else {
                showFeedback(
                    type: .warning,
                    title: "Sinkronisasi Belum Berhasil",
                    message: statusBannerMessage ?? "Layanan ELORA sedang tidak dapat dijangkau. Data lokal tetap aman ditampilkan."
                )
            }
        }
    }
    
    /// Fetches all data directly from the live backend server (`http://localhost:8000/api/v1`)
    func refreshAllData() async {
        apiClient.config = apiConfig
        
        guard currentUser.hasActiveRelation else {
            healthSamples = []
            latestLocation = nil
            locationHistory = []
            statusBannerMessage = EloraNetworkError.unauthorizedCaregiverRelation.localizedDescription
            return
        }
        
        if !isWatchPaired {
            healthSamples = []
            latestLocation = nil
            locationHistory = []
            statusBannerMessage = "Koneksi Apple Watch belum tersambung. Masukkan kode dari jam untuk menyambungkan dan mengaktifkan sensor kesehatan otomatis."
        } else if apiConfig.simulateWatchOffline || deviceStatus.connectionState == .offline {
            statusBannerMessage = "Perangkat Watch sedang luring. Menampilkan Lokasi Terakhir Diketahui & data terakhir yang tersimpan di server."
            latestLocation?.isDeviceOnline = false
        } else {
            statusBannerMessage = nil
        }
        
        await syncWithBackendServer()
        
        if isWatchPaired {
            applyLiveSimulatedVitalsToHealthSamples()
        } else {
            healthSamples = []
            latestLocation = nil
            locationHistory = []
        }
        
        if !currentUser.locationAuthorized {
            latestLocation = nil
            locationHistory = []
        }
        
        if deviceStatus.connectionState == .online && !apiConfig.simulateWatchOffline && !apiConfig.simulateNetworkFailure {
            await flushOfflineQueueIfPossible()
        }
    }
    
    func syncWithBackendServer() async {
        guard !isSyncingWithBackend else { return }
        isSyncingWithBackend = true
        defer { isSyncingWithBackend = false }
        
        apiClient.config = apiConfig
        guard !apiConfig.bearerToken.isEmpty else {
            isConnectedToBackend = false
            return
        }
        
        do {
            // 1. Fetch authenticated user profile (`GET /me`)
            if let me = try? await apiClient.fetchCurrentUser() {
                currentUser.serverUserId = me.id
                if activeCaregiverSlot == 2 {
                    currentUser.fullName = user2Name.isEmpty ? "Siti Rahma" : user2Name
                    currentUser.email = user2Email
                    currentUser.phone = user2Phone
                    currentUser.role = .secondary
                    currentUser.isPrimary = false
                    currentUser.escalationOrder = 2
                } else {
                    if let meEmail = me.email, meEmail.lowercased() == currentUser.email.lowercased() {
                        currentUser.fullName = me.name
                        currentUser.email = meEmail
                        if let phone = me.phone, !phone.isEmpty { currentUser.phone = phone }
                        user1Name = me.name
                        user1Email = meEmail
                        if let phone = me.phone, !phone.isEmpty { user1Phone = phone }
                    } else if currentUser.fullName.isEmpty {
                        currentUser.fullName = user1Name.isEmpty ? me.name : user1Name
                    }
                    currentUser.role = .primary
                    currentUser.isPrimary = true
                    currentUser.escalationOrder = 1
                }
                isConnectedToBackend = true
            }
            
            // 2. Fetch Care Recipients (`GET /care-recipients`)
            let recipients = try await apiClient.fetchCareRecipients()
            isConnectedToBackend = true
            if let first = recipients.first {
                apiConfig.careRecipientId = first.id
                let dob = EloraBackendAPIClient.parseDate(first.birth_date) ?? Date()
                let existingProfile = self.elderlyProfiles.first
                let shouldKeepEmpty = self.keepElderlyProfileFieldsEmptyUntilEdited
                let customElderlyName: String? = {
                    if let existing = existingProfile?.fullName, !existing.isEmpty, existing != "Opa Sudirman" {
                        return existing
                    }
                    return nil
                }()
                
                self.elderlyProfiles = recipients.map { rec in
                    let recDob = shouldKeepEmpty ? Date() : (EloraBackendAPIClient.parseDate(rec.birth_date) ?? dob)
                    let resolvedGender = (existingProfile?.gender.isEmpty == false) ? existingProfile!.gender : (rec.gender ?? "")
                    let resolvedPhone = (existingProfile?.phone.isEmpty == false) ? existingProfile!.phone : (rec.phone ?? "")
                    let resolvedTimezone = (existingProfile?.timezone.isEmpty == false) ? existingProfile!.timezone : (rec.timezone ?? "")
                    let resolvedRel = (existingProfile?.relationship.isEmpty == false) ? existingProfile!.relationship : (rec.relationship_info?.relationship ?? (activeCaregiverSlot == 2 ? user2Relationship : user1Relationship))
                    return ElderlyProfile(
                        id: existingProfile?.id ?? UUID(),
                        serverCareRecipientId: rec.id,
                        fullName: customElderlyName ?? rec.full_name,
                        nickname: shouldKeepEmpty ? "" : (existingProfile?.nickname ?? ""),
                        dateOfBirth: recDob,
                        gender: shouldKeepEmpty ? "" : resolvedGender,
                        phone: shouldKeepEmpty ? "" : resolvedPhone,
                        timezone: shouldKeepEmpty ? "" : resolvedTimezone,
                        status: rec.status ?? "active",
                        relationship: resolvedRel,
                        avatarSymbol: "person.crop.circle.fill",
                        consentGrantedAt: Date(),
                        consentSummary: [
                            "Tombol SOS Darurat & Butuh Bantuan (Tombol & Sensor Gerakan Tangan)",
                            "Deteksi Kesehatan otomatis (Detak Jantung & SpO2) dan Deteksi Jatuh",
                            "Lokasi terakhir & geofence Safe Zone (Adaptive GPS)",
                            "Digital Medical ID saat kondisi darurat (diaudit di server)"
                        ],
                        pairingMode: .familySetupUnvalidated
                    )
                }
                
                if let pivot = first.relationship_info {
                    if activeCaregiverSlot == 2 {
                        currentUser.isPrimary = false
                        currentUser.role = .secondary
                        currentUser.escalationOrder = 2
                    } else {
                        currentUser.isPrimary = pivot.is_primary ?? true
                        currentUser.role = (pivot.is_primary ?? true) ? .primary : .secondary
                        currentUser.escalationOrder = pivot.escalation_order ?? 1
                    }
                    currentUser.canManageMedication = pivot.can_manage_medication ?? true
                    currentUser.canManageProfile = pivot.can_manage_profile ?? true
                    if let cs = pivot.consent_status, let parsed = ConsentStatus(rawValue: cs) {
                        currentUser.consentStatus = parsed
                    }
                }
            }
            
            let recipientId = apiConfig.careRecipientId
            
            // 3. Fetch Caregiver Relationships (`GET /care-recipients/{id}/caregivers`)
            if let relations = try? await apiClient.fetchCaregiverRelationships(careRecipientId: recipientId) {
                if let firstPrimary = relations.first(where: { $0.is_primary ?? true }) {
                    if activeCaregiverSlot == 1, !firstPrimary.resolvedUserName.isEmpty {
                        user1Name = firstPrimary.resolvedUserName
                    }
                }
                if let secondary = relations.first(where: { ($0.is_primary ?? true) == false }),
                   !secondary.resolvedUserName.isEmpty {
                    user2Name = secondary.resolvedUserName
                    if !secondary.relationship.isEmpty {
                        user2Relationship = secondary.relationship
                    }
                }
            }
            ensureDualCaregiverRelationshipsAndSharedWatch(forcePairWatch: false)
            
            // 4. Fetch Paired Apple Watch Devices (`GET /care-recipients/{id}/devices`)
            if let devices = try? await apiClient.fetchDevices(careRecipientId: recipientId),
               let firstDev = devices.first {
                apiConfig.deviceId = firstDev.id ?? 1
                apiConfig.deviceUuid = firstDev.device_uuid
                
                let modelId = firstDev.model_identifier ?? "Watch7,3"
                if modelId.hasPrefix("PAIR:") {
                    let serverCode = String(modelId.dropFirst(5)).trimmingCharacters(in: .whitespacesAndNewlines)
                    if serverCode.count == 6 {
                        self.currentWatchPairingCode = serverCode
                    }
                }
                
                let connState: ConnectionState = {
                    if !isWatchPaired || apiConfig.simulateWatchOffline { return .offline }
                    switch firstDev.connection_status?.lowercased() {
                    case "online": return .online
                    case "offline": return .offline
                    default: return .online
                    }
                }()
                
                let mappedCaps: [SensorCapability] = (firstDev.capabilities ?? []).map { cap in
                    let key = cap.resolvedKey
                    let (title, icon, note): (String, String, String) = {
                        switch key {
                        case "heart_rate":
                            return ("Deteksi Kesehatan (Heart Rate)", "heart.fill", "Pemantauan detak jantung otomatis dari Apple Watch")
                        case "spo2":
                            return ("Deteksi Kesehatan (SpO2)", "lungs.fill", "Pemantauan saturasi oksigen darah dari Apple Watch")
                        case "fall_detection":
                            return ("Sensor Deteksi Jatuh Otomatis", "figure.fall", "Deteksi jatuh lansia & peringatan darurat ke keluarga")
                        case "location":
                            return ("CoreLocation Adaptive GPS", "location.fill", "Pelacakan lokasi otomatis dari jam lansia")
                        default:
                            return ("Sensor \(key)", "applewatch.radiowaves.left.and.right", "Tersinkronisasi dengan server")
                        }
                    }()
                    let avail: SensorAvailabilityStatus = {
                        if key == "spo2" && (denySpO2Permission || !currentUser.healthKitAuthorized) {
                            return .permissionDenied
                        }
                        if !cap.is_supported { return .hardwareUnsupported }
                        return cap.permission_status == "granted" ? .supportedAndAuthorized : .permissionDenied
                    }()
                    return SensorCapability(
                        id: key,
                        capabilityKey: key,
                        name: title,
                        icon: icon,
                        isSupported: cap.is_supported,
                        status: avail,
                        note: note,
                        checkedAt: EloraBackendAPIClient.parseDate(cap.checked_at) ?? Date()
                    )
                }
                
                self.deviceStatus = DeviceStatus(
                    serverDeviceId: firstDev.id ?? 1,
                    careRecipientId: firstDev.care_recipient_id ?? recipientId,
                    deviceUuid: firstDev.device_uuid,
                    platform: firstDev.platform,
                    deviceName: firstDev.device_name ?? "Apple Watch",
                    modelIdentifier: isWatchPaired ? "Watch7,3" : modelId,
                    watchOSVersion: "watchOS 11",
                    pairingMode: firstDev.pairing_mode ?? "family_setup",
                    batteryLevel: firstDev.battery_level ?? 88,
                    isCharging: false,
                    connectionState: connState,
                    lastSeenAt: EloraBackendAPIClient.parseDate(firstDev.last_seen_at) ?? Date(),
                    lastSyncTime: EloraBackendAPIClient.parseDate(firstDev.last_sync_at) ?? Date(),
                    staleThresholdMinutes: 15,
                    isActive: isWatchPaired && (firstDev.is_active ?? true),
                    capabilities: mappedCaps
                )
            }
            
            // 5. Fetch Health Records from Server (`GET /care-recipients/{id}/health/latest` & `/health`)
            let latestRecords = (try? await apiClient.fetchLatestHealthRecords(careRecipientId: recipientId)) ?? []
            let historyRecords = (try? await apiClient.fetchHealthHistory(careRecipientId: recipientId)) ?? []
            let remoteEmergencies = (try? await apiClient.fetchEmergencies(careRecipientId: recipientId)) ?? []
            let hasOpenFallEmergency = remoteEmergencies.contains(where: {
                $0.event_type == "fall_suspected" && $0.status != "resolved" && $0.status != "cancelled"
            }) || activeEmergencyEvents.contains(where: { $0.eventType == .fallSuspected })
            let todayFallEmergenciesCount = remoteEmergencies.filter {
                $0.event_type == "fall_suspected" &&
                $0.status != "cancelled" &&
                (EloraBackendAPIClient.parseDate($0.triggered_at).map { Calendar.current.isDateInToday($0) } ?? true)
            }.count
            ensureFallCountIsForToday()
            
            // Update local live sensor baseline if server returned newer explicit readings (e.g. injected via Backend API)
            if let serverHR = latestRecords.first(where: { $0.metric == "heart_rate" })?.resolvedNumericValue,
               !(recordIsFromLocalSim(latestRecords.first(where: { $0.metric == "heart_rate" }))) {
                self.liveSimulatedHeartRate = Int(serverHR)
            }
            if let serverSpO2 = latestRecords.first(where: { $0.metric == "spo2" })?.resolvedNumericValue,
               !(recordIsFromLocalSim(latestRecords.first(where: { $0.metric == "spo2" }))) {
                self.liveSimulatedSpO2 = Int(serverSpO2)
            }
            if let serverStress = latestRecords.first(where: { $0.metric == "stress_level" })?.resolvedNumericValue,
               !(recordIsFromLocalSim(latestRecords.first(where: { $0.metric == "stress_level" }))) {
                self.liveSimulatedStress = Int(serverStress)
            }
            
            var newSamples: [HealthSample] = []
            let recipientName = currentElderly?.fullName ?? "Lansia"
            let existingFallVal = self.healthSamples.first(where: { $0.metric == .fallDetection })?.numericValue ?? 0
            
            for metricType in HealthMetricType.allCases {
                let record = latestRecords.first(where: { $0.metric == metricType.erdMetricKey })
                let metricHistory = historyRecords
                    .filter { $0.metric == metricType.erdMetricKey }
                    .compactMap { $0.resolvedNumericValue }
                    .reversed()
                
                let isDenied = (metricType == .spO2 && denySpO2Permission) || !currentUser.healthKitAuthorized
                let availability: SensorAvailabilityStatus = isDenied ? .permissionDenied : .supportedAndAuthorized
                
                let simulatedFallbackValue: Double = {
                    switch metricType {
                    case .heartRate: return Double(liveSimulatedHeartRate)
                    case .spO2: return Double(liveSimulatedSpO2)
                    case .stressLevel: return Double(liveSimulatedStress)
                    case .sleep: return liveSimulatedSleep
                    case .steps: return Double(liveSimulatedSteps)
                    case .bloodPressureSystolic: return Double(liveSimulatedSystolic)
                    case .bloodPressureDiastolic: return Double(liveSimulatedDiastolic)
                    case .bodyTemperature: return liveSimulatedTemperature
                    case .respiratoryRate: return Double(liveSimulatedRespiratory)
                    case .fallDetection:
                        let serverFall = Int(record?.resolvedNumericValue ?? 0)
                        let resolvedFallCount = max(liveSimulatedFallCountToday, todayFallEmergenciesCount, serverFall, Int(existingFallVal), hasOpenFallEmergency ? 1 : 0)
                        liveSimulatedFallCountToday = resolvedFallCount
                        return Double(resolvedFallCount)
                    }
                }()
                
                let rawValue: Double? = {
                    if isDenied { return nil }
                    if metricType == .fallDetection {
                        let serverFall = Int(record?.resolvedNumericValue ?? 0)
                        let resolvedFallCount = max(liveSimulatedFallCountToday, todayFallEmergenciesCount, serverFall, Int(existingFallVal), hasOpenFallEmergency ? 1 : 0)
                        liveSimulatedFallCountToday = resolvedFallCount
                        return Double(resolvedFallCount)
                    }
                    if let recVal = record?.resolvedNumericValue, !recordIsFromLocalSim(record) {
                        return recVal
                    }
                    return isWatchPaired ? simulatedFallbackValue : (record?.resolvedNumericValue ?? simulatedFallbackValue)
                }()
                
                let (baselineText, lower, upper): (String, Double, Double) = {
                    switch metricType {
                    case .heartRate: return ("60 – 90 BPM", 60, 90)
                    case .spO2: return ("95% – 100%", 95, 100)
                    case .stressLevel: return ("10 – 50 (Tenang–Normal)", 10, 50)
                    case .sleep: return ("6.5 – 8.0 jam", 6.5, 8.0)
                    case .steps: return ("2.000 – 5.000 langkah", 2000, 5000)
                    case .bloodPressureSystolic: return ("110 – 135 mmHg", 110, 135)
                    case .bloodPressureDiastolic: return ("70 – 85 mmHg", 70, 85)
                    case .bodyTemperature: return ("36.1 – 37.2 °C", 36.1, 37.2)
                    case .respiratoryRate: return ("12 – 20 napas/mnt", 12, 20)
                    case .fallDetection: return ("0 kejadian", 0, 0)
                    }
                }()
                
                let isAnomaly: Bool = {
                    guard let val = rawValue else { return false }
                    if simulateAnomalyMode && (metricType == .heartRate || metricType == .spO2) { return true }
                    switch metricType {
                    case .heartRate, .bloodPressureSystolic, .bloodPressureDiastolic, .bodyTemperature, .respiratoryRate:
                        return val < lower || val > upper
                    case .spO2:
                        return val < lower
                    case .stressLevel:
                        return val > 70
                    case .fallDetection:
                        return hasOpenFallEmergency
                    default:
                        return false
                    }
                }()
                
                let anomalyNote: String? = {
                    guard isAnomaly, let val = rawValue else { return nil }
                    switch metricType {
                    case .heartRate:
                        return "Detak jantung (\(Int(val)) BPM) di luar rentang baseline \(recipientName) (\(baselineText)). Sinyal pengecekan, bukan diagnosis medis."
                    case .spO2:
                        return "Saturasi oksigen (\(Int(val))%) di bawah rentang normal (\(baselineText)). Sinyal pengecekan, bukan diagnosis medis."
                    case .stressLevel:
                        return "Tingkat stres HRV (\(Int(val))) meningkat di atas rentang harian (\(baselineText)). Sinyal pengecekan keluarga."
                    case .bloodPressureSystolic, .bloodPressureDiastolic:
                        return "Tekanan darah (\(Int(val)) mmHg) di luar rentang baseline (\(baselineText))."
                    case .bodyTemperature:
                        return "Suhu tubuh (\(String(format: "%.1f", val)) °C) di luar rentang normal (\(baselineText))."
                    case .respiratoryRate:
                        return "Laju pernapasan (\(Int(val)) napas/mnt) di luar rentang normal (\(baselineText))."
                    case .fallDetection:
                        return "Sensor Apple Watch mencatat insiden deteksi jatuh."
                    default:
                        return nil
                    }
                }()
                
                let measuredDate: Date? = {
                    if isDenied { return nil }
                    if simulateStaleDataMode || deviceStatus.connectionState == .offline {
                        return Date().addingTimeInterval(-3600 * 2)
                    }
                    if isWatchPaired {
                        return Date()
                    }
                    return EloraBackendAPIClient.parseDate(record?.measured_at) ?? Date()
                }()
                
                let histArray = Array(metricHistory)
                newSamples.append(
                    HealthSample(
                        id: UUID(),
                        metric: metricType,
                        numericValue: rawValue,
                        timestamp: measuredDate,
                        receivedAt: EloraBackendAPIClient.parseDate(record?.received_at) ?? Date(),
                        sourceName: isWatchPaired ? "Apple Watch Series 9 • Live Stream (\(activeHealthSimulationPreset.shortLabel))" : "Apple Watch • Server (\(record?.source ?? "watch_app"))",
                        erdSource: record?.source ?? "watch_app",
                        idempotencyKey: record?.idempotency_key ?? "\(metricType.erdMetricKey)-\(Int(Date().timeIntervalSince1970))",
                        availability: availability,
                        baselineRange: baselineText,
                        lowerBound: lower,
                        upperBound: upper,
                        isAnomaly: isAnomaly,
                        anomalyReason: anomalyNote,
                        historicalValues: histArray.isEmpty ? (rawValue.map { [$0] } ?? []) : histArray
                    )
                )
            }
            self.healthSamples = self.isWatchPaired ? newSamples : []
            
            // 6. Fetch Safe Zones (`GET /care-recipients/{id}/safe-zones`)
            if let remoteZones = try? await apiClient.fetchSafeZones(careRecipientId: recipientId) {
                self.safeZones = remoteZones.map {
                    SafeZone(
                        id: UUID(),
                        serverSafeZoneId: $0.id,
                        careRecipientId: $0.care_recipient_id ?? recipientId,
                        name: $0.name,
                        latitude: $0.latitude,
                        longitude: $0.longitude,
                        radiusMeters: Double($0.radius_m),
                        isActive: $0.is_active ?? true,
                        notifyOnExit: true,
                        notifyOnEnter: true
                    )
                }
            }
            
            // 7. Fetch Latest Location & History (`GET /care-recipients/{id}/location/latest` & `/location/history`)
            if currentUser.locationAuthorized && self.isWatchPaired {
                let isOnline = deviceStatus.connectionState == .online && !apiConfig.simulateWatchOffline
                if let loc = try? await apiClient.fetchLatestLocation(careRecipientId: recipientId) {
                    let ts = isOnline ? Date() : Date().addingTimeInterval(-3600)
                    let addr = loc.address ?? self.formatCoordinateAddress(lat: loc.latitude, lng: loc.longitude)
                    self.latestLocation = LocationSample(
                        id: UUID(),
                        serverLocationId: loc.id,
                        latitude: loc.latitude,
                        longitude: loc.longitude,
                        accuracyMeters: loc.accuracy_m ?? 10.0,
                        altitudeMeters: loc.altitude_m,
                        speedMps: loc.speed_mps,
                        addressName: addr,
                        timestamp: ts,
                        receivedAt: EloraBackendAPIClient.parseDate(loc.received_at) ?? Date(),
                        isDeviceOnline: isOnline,
                        source: "watch_gps_live",
                        idempotencyKey: loc.idempotency_key ?? "loc-server"
                    )
                } else {
                    self.updateAutomaticWatchLocationOnPaired(pushToServer: false)
                }
                
                if let hist = try? await apiClient.fetchLocationHistory(careRecipientId: recipientId), !hist.isEmpty {
                    let mappedHist = hist.map { item in
                        LocationSample(
                            id: UUID(),
                            serverLocationId: item.id,
                            latitude: item.latitude,
                            longitude: item.longitude,
                            accuracyMeters: item.accuracy_m ?? 10.0,
                            altitudeMeters: item.altitude_m,
                            speedMps: item.speed_mps,
                            addressName: item.address ?? self.formatCoordinateAddress(lat: item.latitude, lng: item.longitude),
                            timestamp: EloraBackendAPIClient.parseDate(item.recorded_at) ?? Date(),
                            receivedAt: EloraBackendAPIClient.parseDate(item.received_at) ?? Date(),
                            isDeviceOnline: isOnline,
                            source: item.source ?? "watch_app",
                            idempotencyKey: item.idempotency_key ?? "loc-hist"
                        )
                    }
                    // Hanya ambil per 3 koordinat dan maksimal 5 titik agar Riwayat Kunjungan tidak menampilkan semua koordinat
                    let sampledHist = mappedHist.enumerated().compactMap { idx, sample in
                        (idx % 3 == 0) ? sample : nil
                    }
                    self.locationHistory = Array((sampledHist.isEmpty ? mappedHist : sampledHist).prefix(5))
                }
                
                // Also sync active journey from GET /care-recipients/{id}/dashboard if available
                if let dash = try? await apiClient.fetchDashboardSummary(careRecipientId: recipientId) {
                    if let remoteJourney = dash.active_journey, (remoteJourney.status ?? "active") == "active" {
                        let destLabel = remoteJourney.destination_label ?? "Perjalanan Lansia"
                        self.activeJourney = ActiveJourney(
                            id: self.activeJourney?.id ?? UUID(),
                            serverJourneyId: remoteJourney.id,
                            careRecipientId: recipientId,
                            title: destLabel,
                            destinationName: destLabel,
                            startedAt: EloraBackendAPIClient.parseDate(remoteJourney.started_at) ?? Date(),
                            endedAt: nil,
                            startedBy: "Keluarga / Watch",
                            status: "active",
                            isActive: true
                        )
                    }
                }
            } else {
                self.latestLocation = nil
                self.locationHistory = []
            }
            
            // 8. Fetch Medications & Intakes (`GET /care-recipients/{id}/medications` & `/medication-history`)
            if let remoteMeds = try? await apiClient.fetchMedications(careRecipientId: recipientId) {
                let remoteIntakes = (try? await apiClient.fetchMedicationIntakes(careRecipientId: recipientId)) ?? []
                self.medications = remoteMeds.map { med in
                    let firstSched = med.schedules?.first
                    let rawTime = firstSched?.scheduled_time ?? "08:00:00"
                    let shortTime = String(rawTime.prefix(5)) + " WIB"
                    let matchingIntake = remoteIntakes.first(where: { $0.medication_id == med.id })
                    
                    let status: MedicationConfirmationStatus = {
                        switch matchingIntake?.status {
                        case "taken": return .taken
                        case "skipped": return .skipped
                        default: return .unconfirmed
                        }
                    }()
                    
                    return MedicationSchedule(
                        id: UUID(),
                        serverMedicationId: med.id ?? 1,
                        serverScheduleId: firstSched?.id ?? 1,
                        serverIntakeId: matchingIntake?.id,
                        medicineName: med.name,
                        dosage: med.dosage ?? "1 dosis",
                        timeString: shortTime,
                        timeZoneIdentifier: firstSched?.timezone ?? "Asia/Jakarta",
                        instructions: med.instructions ?? "Sesuai petunjuk dokter",
                        prescribedBy: "Resep Tercatat di Server",
                        remainingStock: Int(med.stock_quantity ?? 0),
                        refillThreshold: Int(med.refill_threshold ?? 5),
                        status: status,
                        confirmedAt: EloraBackendAPIClient.parseDate(matchingIntake?.confirmed_at),
                        confirmedBy: matchingIntake?.confirmed_by,
                        syncedWithServer: true,
                        idempotencyKey: "MED-SRV-\(med.id ?? 1)"
                    )
                }
            }
            
            // 9. Fetch Nutrition Guidelines & Logs (`GET /care-recipients/{id}/nutrition-guidelines` & `/nutrition-logs`)
            if let remoteGuides = try? await apiClient.fetchNutritionGuidelines(careRecipientId: recipientId) {
                self.nutritionGuides = remoteGuides.map { g in
                    VerifiedNutritionGuide(
                        id: UUID(),
                        serverGuidelineId: g.id ?? 1,
                        title: g.title,
                        category: g.guideline_data?.category ?? "Panduan Gizi",
                        recommendationText: g.guideline_data?.recommendation ?? g.title,
                        verifiedByAuthority: g.source_note ?? "Tenaga Medis Terverifikasi",
                        verifiedDate: EloraBackendAPIClient.parseDate(g.verified_at) ?? Date(),
                        restrictionNotes: g.guideline_data?.restriction_notes ?? "Bukan diagnosis medis otomatis."
                    )
                }
            }
            
            if let remoteLogs = try? await apiClient.fetchNutritionLogs(careRecipientId: recipientId) {
                self.nutritionLogs = remoteLogs.map { l in
                    let mealLabel: String = {
                        switch l.meal_type {
                        case "breakfast": return "Sarapan Pagi"
                        case "lunch": return "Makan Siang"
                        case "dinner": return "Makan Malam"
                        case "snack": return "Camilan"
                        default: return l.meal_type ?? "Catatan Makan"
                        }
                    }()
                    return NutritionLogEntry(
                        id: UUID(),
                        serverLogId: l.id,
                        mealType: mealLabel,
                        description: l.description,
                        reviewStatus: l.review_status ?? "within_recorded_guidance",
                        loggedAt: EloraBackendAPIClient.parseDate(l.logged_at) ?? Date(),
                        waterGlasses: l.nutrition_data?.water_glasses ?? 1
                    )
                }
                self.dailyWaterGlasses = self.nutritionLogs.reduce(0) { $0 + $1.waterGlasses }
                self.mealSchedules = self.nutritionLogs.map { entry in
                    MealSchedule(
                        id: entry.id,
                        mealName: entry.mealType,
                        timeString: entry.loggedAt.formatted(date: .omitted, time: .shortened),
                        menuRecommendation: entry.description,
                        isCompleted: true,
                        confirmedAt: entry.loggedAt
                    )
                }
            }
            
            // 10. Fetch Digital Medical ID (`GET /care-recipients/{id}/medical-id` & `/emergency-medical-summary`)
            if let profile = try? await apiClient.fetchMedicalID(careRecipientId: recipientId) {
                let emergencySummary = try? await apiClient.fetchEmergencyMedicalSummary(careRecipientId: recipientId)
                let elderly = currentElderly
                
                let conditionsList = (profile.conditions ?? []).map { cond in
                    if let notes = cond.notes, !notes.isEmpty {
                        return "\(cond.name) (\(notes))"
                    }
                    return cond.name
                }
                let allergiesList = (profile.allergies ?? []).map { al in
                    if let reaction = al.reaction, !reaction.isEmpty {
                        return "\(al.substance) (\(reaction))"
                    }
                    return al.substance
                }
                let medsList = self.medications.map { "\($0.medicineName) (\($0.dosage) • \($0.timeString))" }
                
                var contactsList: [String] = self.caregiverRelationships.map { rel in
                    "\(rel.caregiverName) — \(rel.relationship)"
                }
                if let extraContacts = emergencySummary?.emergency_contacts {
                    for c in extraContacts {
                        contactsList.append("\(c.name) (\(c.type ?? "Kontak Darurat")) — \(c.phone)")
                    }
                }
                
                let shouldKeepEmpty = self.keepElderlyProfileFieldsEmptyUntilEdited
                self.medicalID = DigitalMedicalID(
                    serverProfileId: profile.id ?? 1,
                    careRecipientId: profile.care_recipient_id ?? recipientId,
                    fullName: elderly?.fullName ?? emergencySummary?.full_name ?? "",
                    dateOfBirth: elderly?.dateOfBirth ?? EloraBackendAPIClient.parseDate(emergencySummary?.birth_date) ?? Date(),
                    bloodType: shouldKeepEmpty ? self.medicalID.bloodType : (self.medicalID.bloodType.isEmpty ? (profile.blood_type ?? "") : self.medicalID.bloodType),
                    medicalConditions: shouldKeepEmpty ? self.medicalID.conditionItems.map(\.formattedSummary) : conditionsList,
                    allergies: shouldKeepEmpty ? self.medicalID.allergyItems.map(\.formattedSummary) : allergiesList,
                    conditionItems: self.medicalID.conditionItems,
                    allergyItems: self.medicalID.allergyItems,
                    backupContacts: self.medicalID.backupContacts,
                    routineMedications: medsList,
                    emergencyContacts: contactsList,
                    preferredHospital: shouldKeepEmpty ? self.medicalID.preferredHospital : (self.medicalID.preferredHospital.isEmpty ? (profile.preferred_hospital ?? "") : self.medicalID.preferredHospital),
                    preferredHospitalPhone: self.medicalID.preferredHospitalPhone,
                    preferredHospitalAddress: self.medicalID.preferredHospitalAddress,
                    criticalNotes: shouldKeepEmpty ? self.medicalID.criticalNotes : (self.medicalID.criticalNotes.isEmpty ? (profile.emergency_notes ?? "") : self.medicalID.criticalNotes),
                    primaryDoctorName: self.medicalID.primaryDoctorName,
                    insuranceOrBPJSNumber: self.medicalID.insuranceOrBPJSNumber,
                    lastUpdated: EloraBackendAPIClient.parseDate(profile.updated_at) ?? Date(),
                    emergencyAuditLogs: self.medicalID.emergencyAuditLogs
                )
            }
            
            // 11. Map Emergency Events already fetched in Step 5 (`GET /care-recipients/{id}/emergencies`)
            if !remoteEmergencies.isEmpty || !self.hasCompletedInitialEmergencyFetch {
                let isFirstFetch = !self.hasCompletedInitialEmergencyFetch
                self.hasCompletedInitialEmergencyFetch = true
                
                var mappedEvents: [EmergencyEvent] = []
                for ev in remoteEmergencies {
                    let evType = EmergencyEventType(rawValue: ev.event_type) ?? .sos
                    let detMethod = EmergencyDetectionMethod(rawValue: ev.detection_method ?? "manual") ?? .manual
                    let level: EmergencyLevel = {
                        switch ev.severity {
                        case "health_check": return .level1HealthCheck
                        case "urgent": return .level2UrgentAssistance
                        default: return .level3EmergencySOS
                        }
                    }()
                    let state = EmergencyEventState(rawValue: ev.status) ?? .open
                    let locSample: LocationSample? = ev.location.map { loc in
                        LocationSample(
                            id: UUID(),
                            serverLocationId: loc.id,
                            latitude: loc.latitude,
                            longitude: loc.longitude,
                            accuracyMeters: loc.accuracy_m ?? 12.5,
                            addressName: self.formatCoordinateAddress(lat: loc.latitude, lng: loc.longitude),
                            timestamp: EloraBackendAPIClient.parseDate(loc.recorded_at) ?? Date(),
                            isDeviceOnline: true,
                            source: loc.source ?? "emergency_trigger"
                        )
                    }
                    
                    let parts = (ev.description ?? evType.displayName).components(separatedBy: ": ")
                    let title = parts.first ?? evType.displayName
                    let reason = parts.count > 1 ? parts.dropFirst().joined(separator: ": ") : (ev.description ?? "")
                    
                    // Preserve existing UUID if we already have this event (by serverEventId or recent local bridge event)
                    let existingLocal = self.emergencyEvents.first(where: { $0.serverEventId == ev.id })
                        ?? self.emergencyEvents.first(where: {
                            $0.serverEventId == nil &&
                            $0.eventType == evType &&
                            $0.state == .open &&
                            abs($0.createdAt.timeIntervalSinceNow) < 45
                        })
                    let eventModel = EmergencyEvent(
                        id: existingLocal?.id ?? UUID(),
                        serverEventId: ev.id,
                        eventType: evType,
                        detectionMethod: detMethod,
                        level: level,
                        triggerTitle: title,
                        triggerReason: reason,
                        triggeredFrom: existingLocal?.triggeredFrom ?? "Server ELORA (#\(ev.id))",
                        createdAt: EloraBackendAPIClient.parseDate(ev.triggered_at) ?? Date(),
                        state: state,
                        acknowledgedBy: ev.acknowledged_by?.name ?? existingLocal?.acknowledgedBy,
                        acknowledgedAt: EloraBackendAPIClient.parseDate(ev.acknowledged_at) ?? existingLocal?.acknowledgedAt,
                        resolvedBy: ev.resolved_by?.name ?? existingLocal?.resolvedBy,
                        resolvedAt: EloraBackendAPIClient.parseDate(ev.resolved_at) ?? existingLocal?.resolvedAt,
                        resolutionNotes: ev.resolution_note ?? existingLocal?.resolutionNotes,
                        lastKnownLocation: locSample ?? existingLocal?.lastKnownLocation ?? self.latestLocation,
                        escalationChain: existingLocal?.escalationChain ?? self.buildEscalationChain(activeIndex: 0),
                        currentEscalationIndex: existingLocal?.currentEscalationIndex ?? 0,
                        elderlyRespondedFine: existingLocal?.elderlyRespondedFine
                    )
                    mappedEvents.append(eventModel)
                    
                    let recentlyTriggeredLocally = self.inFlightEmergencyTypes.contains(evType) ||
                        (self.recentEmergencyTriggerTimes[evType].map { Date().timeIntervalSince($0) < 45.0 } ?? false) ||
                        (existingLocal != nil)
                    
                    if isFirstFetch || recentlyTriggeredLocally {
                        self.notifiedServerEmergencyIds.insert(ev.id)
                    } else if !self.notifiedServerEmergencyIds.contains(ev.id) {
                        self.notifiedServerEmergencyIds.insert(ev.id)
                        if state == .open && self.currentUser.notificationAuthorized {
                            let shouldRing = (level == .level3EmergencySOS || level == .level2UrgentAssistance)
                            EloraNotificationAndHapticService.shared.scheduleImmediatePushNotification(
                                title: "[\(level.shortBadge)] \(title)",
                                body: reason,
                                category: "EMERGENCY",
                                isUrgent: true,
                                deduplicationKey: "emg-\(evType.rawValue)-\(ev.id)",
                                startIncomingCallRingtone: shouldRing
                            )
                        }
                    }
                }
                self.emergencyEvents = mappedEvents
                
                // If all emergencies are now resolved/cancelled, ensure any SOS ringtone is stopped
                if self.activeEmergencyEvents.isEmpty && self.isSOSAlarmRinging {
                    EloraNotificationAndHapticService.shared.stopContinuousSOSRingtone(clearIncidentKey: true)
                }
            }
            
            // 12. Fetch Notifications (`GET /notifications`)
            if let remoteNotifs = try? await apiClient.fetchNotifications() {
                self.notifications = remoteNotifs.map {
                    AppNotificationItem(
                        id: UUID(),
                        serverNotificationId: $0.id,
                        title: $0.title,
                        body: $0.body,
                        category: ($0.type ?? "INFO").uppercased(),
                        priority: $0.priority ?? "normal",
                        deliveryStatus: $0.delivery_status ?? "sent",
                        createdAt: EloraBackendAPIClient.parseDate($0.created_at) ?? Date(),
                        isRead: $0.read_at != nil
                    )
                }
            }
            ensureValidUserAndElderlyProfileLoaded()
        } catch {
            isConnectedToBackend = false
            statusBannerMessage = EloraNetworkError.userFriendlyMessage(from: error)
            ensureValidUserAndElderlyProfileLoaded()
        }
    }
    
    private func recordIsFromLocalSim(_ record: BackendHealthRecordDTO?) -> Bool {
        guard let key = record?.idempotency_key else { return true }
        return key.hasPrefix("sim-")
    }
    
    private func formatCoordinateAddress(lat: Double, lng: Double) -> String {
        if let zone = safeZones.first(where: { abs($0.latitude - lat) < 0.01 && abs($0.longitude - lng) < 0.01 }) {
            return zone.name
        }
        return String(format: "Koordinat GPS (%.4f, %.4f)", lat, lng)
    }
    
    // MARK: - Apple Watch Dedicated Actions (1. Tombol SOS, 2. Butuh Bantuan, 3. Sensor Gerakan Tangan, 4. Deteksi Kesehatan, 5. Deteksi Jatuh)
    
    /// 1. Tombol SOS Darurat dari Apple Watch Lansia (`event_type: "sos"`, `detection_method: "manual"`)
    func triggerWatchSOSButton(source: String = "ELORA Watch (Tombol SOS)", fromWatchBridge: Bool = false) async {
        let nowTs = Date().timeIntervalSince1970
        lastHandledWatchSOSTimestamp = nowTs
        if !fromWatchBridge {
            writeSharedLocalWatchState(isPaired: isWatchPaired, code: nil, sosTimestamp: nowTs)
        }
        await triggerEmergencyEvent(
            level: .level3EmergencySOS,
            eventType: .sos,
            detectionMethod: .manual,
            title: "SOS Darurat dari Apple Watch",
            reason: "Lansia mengaktifkan sinyal SOS Darurat. Notifikasi dikirim 1x dengan dering panggilan darurat berulang hingga dimatikan.",
            source: source,
            fromWatchBridge: fromWatchBridge
        )
    }
    
    /// 1B. Tombol Butuh Bantuan (Need Assistance - Level 2) dari Apple Watch Lansia atau Keluarga
    func triggerWatchNeedAssistanceButton(source: String = "ELORA Watch (Butuh Bantuan)", fromWatchBridge: Bool = false) async {
        let nowTs = Date().timeIntervalSince1970
        lastHandledWatchNeedAssistanceTimestamp = nowTs
        if !fromWatchBridge {
            writeSharedLocalWatchState(isPaired: isWatchPaired, code: nil, needAssistanceTimestamp: nowTs)
        }
        let elderlyName = currentElderly?.fullName ?? "Lansia"
        await triggerEmergencyEvent(
            level: .level2UrgentAssistance,
            eventType: .manualHelp,
            detectionMethod: .manual,
            title: "Butuh Bantuan — \(elderlyName)",
            reason: "\(elderlyName) meminta bantuan pendampingan keluarga (Level 2 — Butuh Bantuan).",
            source: source,
            fromWatchBridge: fromWatchBridge
        )
    }
    
    /// 1C. Sensor Gerakan Tangan Tertentu (Hand Gesture Sensor) untuk memicu SOS, Butuh Bantuan, atau Mematikan SOS
    func triggerHandGestureSensor(_ gesture: HandGestureTriggerType, fromWatchBridge: Bool = false) async {
        let now = Date()
        let nowTs = now.timeIntervalSince1970
        lastDetectedHandGesture = gesture
        lastDetectedHandGestureTime = now
        lastHandledWatchHandGestureTimestamp = nowTs
        
        if !fromWatchBridge {
            writeSharedLocalWatchState(
                isPaired: isWatchPaired,
                code: isWatchPaired ? nil : currentWatchPairingCode,
                handGestureRaw: gesture.rawValue,
                handGestureTimestamp: nowTs
            )
        }
        
        let elderlyName = currentElderly?.fullName ?? "Lansia"
        
        switch gesture {
        case .wristShakeSOS:
            await triggerEmergencyEvent(
                level: .level3EmergencySOS,
                eventType: .sos,
                detectionMethod: .deviceEvent,
                title: "SOS Darurat via Sensor Gerakan Tangan",
                reason: "Sensor gerak Apple Watch mendeteksi gerakan '\(gesture.title)' oleh \(elderlyName).",
                source: "Sensor Gerakan Tangan Watch (\(gesture.shortLabel))",
                fromWatchBridge: fromWatchBridge
            )
        case .doubleClenchAssist, .raiseAndTwistHelp:
            await triggerEmergencyEvent(
                level: .level2UrgentAssistance,
                eventType: .manualHelp,
                detectionMethod: .deviceEvent,
                title: "Butuh Bantuan via Sensor Gerakan Tangan",
                reason: "Sensor gerak Apple Watch mendeteksi gerakan '\(gesture.title)' oleh \(elderlyName) untuk meminta bantuan keluarga.",
                source: "Sensor Gerakan Tangan Watch (\(gesture.shortLabel))",
                fromWatchBridge: fromWatchBridge
            )
        case .calmWaveCancel:
            turnOffActiveEmergency(by: "\(elderlyName) (Sensor Gerakan Tangan Watch)", broadcastToBridge: !fromWatchBridge)
        }
    }
    
    /// Mematikan bunyi dering panggilan SOS saja tanpa menutup tiket darurat
    func silenceSOSRingingSoundOnly() {
        EloraNotificationAndHapticService.shared.stopContinuousSOSRingtone(clearIncidentKey: false)
        isSOSAlarmRinging = false
    }
    
    /// Mematikan SOS & Butuh Bantuan sepenuhnya (baik oleh Keluarga di HP maupun oleh Lansia di Apple Watch)
    func turnOffActiveEmergency(by actor: String, broadcastToBridge: Bool = true) {
        let now = Date()
        let nowTs = now.timeIntervalSince1970
        lastHandledWatchClearEmergencyTimestamp = nowTs
        recentEmergencyTriggerTimes.removeAll()
        
        // 1. Stop continuous phone-call ringing alarm immediately
        EloraNotificationAndHapticService.shared.stopContinuousSOSRingtone(clearIncidentKey: true)
        isSOSAlarmRinging = false
        isWatchFallAlertPending = false
        activeWatchHealthCheckPrompt = nil
        activeWatchVibrationBanner = nil
        
        // 2. Clear active fall anomaly state while keeping today's recorded fall count
        if let fallIdx = healthSamples.firstIndex(where: { $0.metric == .fallDetection }) {
            healthSamples[fallIdx].numericValue = Double(liveSimulatedFallCountToday)
            healthSamples[fallIdx].isAnomaly = false
            healthSamples[fallIdx].anomalyReason = nil
        }
        
        // 3. Resolve all open/acknowledged emergency events
        let openEventIds = activeEmergencyEvents.map(\.id)
        for id in openEventIds {
            resolveEvent(
                eventId: id,
                notes: "SOS / Butuh Bantuan dimatikan dan dikonfirmasi aman oleh \(actor).",
                showUserFeedback: false
            )
        }
        
        if broadcastToBridge {
            writeSharedLocalWatchState(
                isPaired: isWatchPaired,
                code: isWatchPaired ? nil : currentWatchPairingCode,
                fallDetected: false,
                clearEmergencyTimestamp: nowTs
            )
        }
        
        notifications.insert(
            AppNotificationItem(
                id: UUID(),
                title: "SOS / Butuh Bantuan Dimatikan oleh \(actor)",
                body: "Dering darurat dihentikan dan status kondisi lansia telah dinyatakan aman.",
                category: "EMERGENCY_CLEARED",
                createdAt: now,
                isRead: false
            ),
            at: 0
        )
    }
    
    // MARK: - Simulasi Lokasi Berjalan Live ("Seolah Lagi Jalan")
    
    func startSimulatedWalkingMovement() {
        guard isWatchPaired else {
            showFeedback(
                type: .warning,
                title: "Apple Watch Belum Tersambung",
                message: "Sambungkan kode Apple Watch terlebih dahulu untuk mengaktifkan pergerakan lokasi GPS jam lansia."
            )
            return
        }
        guard !isWalkingSimulationActive else { return }
        isWalkingSimulationActive = true
        applyHealthSimulationPreset(.morningWalk, triggerAlertIfNeeded: false)
        if activeJourney == nil {
            startJourney(title: "Simulasi Jalan Pagi Lansia", destination: "Taman & Minimarket Kompleks", startedBy: "Simulator Lokasi Berjalan")
        }
        
        walkingSimulationTask?.cancel()
        walkingSimulationTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self, self.isWalkingSimulationActive, self.isWatchPaired else { break }
                self.stepSimulatedWalkingLocation()
                try? await Task.sleep(nanoseconds: 2_400_000_000) // Advance waypoint every 2.4 seconds
            }
        }
    }
    
    func stopSimulatedWalkingMovement() {
        isWalkingSimulationActive = false
        walkingSimulationTask?.cancel()
        walkingSimulationTask = nil
    }
    
    func stepSimulatedWalkingLocation() {
        guard isWatchPaired else {
            showFeedback(
                type: .warning,
                title: "Apple Watch Belum Tersambung",
                message: "Sambungkan kode Apple Watch terlebih dahulu untuk melihat pergerakan lokasi GPS."
            )
            return
        }
        guard !simulatedWalkingRoute.isEmpty else { return }
        let waypoint = simulatedWalkingRoute[currentWalkingWaypointIndex % simulatedWalkingRoute.count]
        currentWalkingWaypointIndex = (currentWalkingWaypointIndex + 1) % simulatedWalkingRoute.count
        
        liveSimulatedSteps += Int.random(in: 22...38)
        liveSimulatedHeartRate = clamp(liveSimulatedHeartRate + Int.random(in: -2...3), min: 92, max: 106)
        applyLiveSimulatedVitalsToHealthSamples()
        
        locationHistorySamplingStepCount += 1
        // Hanya rekam ke Riwayat Kunjungan per 3 titik koordinat agar tidak menampilkan semua koordinat langkah demi langkah
        let shouldRecordVisit = (locationHistorySamplingStepCount == 1) || (locationHistorySamplingStepCount % 3 == 0)
        
        simulateLocationPreset(
            name: "Langkah #\(waypoint.stepNumber): \(waypoint.name) (\(waypoint.distanceFromHomeMeters)m dari Rumah)",
            latitude: waypoint.latitude,
            longitude: waypoint.longitude,
            isOutsideSafeZone: waypoint.isOutsideSafeZone,
            recordInHistory: shouldRecordVisit
        )
    }
    
    /// Mengosongkan seluruh field profil lansia selain Nama Lengkap sesuai permintaan user
    func resetElderlyProfileToEmptyExceptName(customName: String? = nil) {
        keepElderlyProfileFieldsEmptyUntilEdited = true
        let retainedName: String = {
            if let customName, !customName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return customName.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            let current = currentElderly?.fullName ?? medicalID.fullName
            return current.isEmpty ? "Opa Sudirman" : current
        }()
        
        if elderlyProfiles.indices.contains(selectedElderlyIndex) {
            elderlyProfiles[selectedElderlyIndex].fullName = retainedName
            elderlyProfiles[selectedElderlyIndex].nickname = ""
            elderlyProfiles[selectedElderlyIndex].gender = ""
            elderlyProfiles[selectedElderlyIndex].phone = ""
            elderlyProfiles[selectedElderlyIndex].relationship = ""
            elderlyProfiles[selectedElderlyIndex].timezone = ""
        } else {
            elderlyProfiles = [
                ElderlyProfile(
                    id: UUID(),
                    serverCareRecipientId: apiConfig.careRecipientId,
                    fullName: retainedName,
                    nickname: "",
                    dateOfBirth: Date(),
                    gender: "",
                    phone: "",
                    timezone: "",
                    status: "active",
                    relationship: ""
                )
            ]
        }
        
        medicalID = DigitalMedicalID(
            serverProfileId: medicalID.serverProfileId,
            careRecipientId: apiConfig.careRecipientId,
            fullName: retainedName,
            dateOfBirth: Date(),
            bloodType: "",
            medicalConditions: [],
            allergies: [],
            conditionItems: [],
            allergyItems: [],
            backupContacts: [],
            routineMedications: [],
            emergencyContacts: [],
            preferredHospital: "",
            preferredHospitalPhone: "",
            preferredHospitalAddress: "",
            criticalNotes: "",
            primaryDoctorName: "",
            insuranceOrBPJSNumber: "",
            lastUpdated: Date(),
            emergencyAuditLogs: []
        )
    }
    
    /// 2. Deteksi Kesehatan dari Apple Watch Lansia (`POST /health/sync` & `event_type: "health_anomaly"`)
    func syncWatchHealthDetection(heartRate: Double, spO2: Double, triggerAnomalyAlert: Bool = false) async {
        let now = Date()
        let isAnomalous = triggerAnomalyAlert || heartRate > 100 || heartRate < 55 || spO2 < 94
        let elderlyName = currentElderly?.fullName ?? "Lansia"
        
        liveSimulatedHeartRate = Int(heartRate)
        liveSimulatedSpO2 = Int(spO2)
        if isAnomalous {
            liveSimulatedStress = 78
            activeHealthSimulationPreset = .tachycardiaHypoxia
        }
        applyLiveSimulatedVitalsToHealthSamples()
        writeSharedLocalWatchState(isPaired: isWatchPaired, code: nil)
        
        let items = [
            BackendHealthSampleSyncItemDTO(
                idempotency_key: "watch-hr-\(Int(now.timeIntervalSince1970))-\(UUID().uuidString.prefix(4))",
                metric: "heart_rate",
                value: heartRate,
                unit: "bpm",
                measured_at: EloraBackendAPIClient.isoString(from: now),
                source: "watch_app"
            ),
            BackendHealthSampleSyncItemDTO(
                idempotency_key: "watch-spo2-\(Int(now.timeIntervalSince1970))-\(UUID().uuidString.prefix(4))",
                metric: "spo2",
                value: spO2,
                unit: "%",
                measured_at: EloraBackendAPIClient.isoString(from: now),
                source: "watch_app"
            )
        ]
        _ = try? await apiClient.syncHealthSamples(items)
        deviceStatus.lastSyncTime = now
        
        if isAnomalous {
            await triggerEmergencyEvent(
                level: .level1HealthCheck,
                eventType: .healthAnomaly,
                detectionMethod: .personalizedAnomaly,
                title: "Deteksi Kesehatan: Anomali Vital (\(Int(heartRate)) BPM • \(Int(spO2))%)",
                reason: "Sensor Apple Watch mendeteksi detak jantung \(Int(heartRate)) BPM & SpO2 \(Int(spO2))% pada \(elderlyName). Perlu pengecekan keluarga.",
                source: "ELORA Watch (Deteksi Kesehatan)"
            )
        }
    }
    
    /// 3. Deteksi Jatuh Otomatis dari Apple Watch Lansia (`event_type: "fall_suspected"`, `detection_method: "device_event"`)
    func triggerWatchFallDetection(fromWatchBridge: Bool = false) async {
        let now = Date()
        let nowTs = now.timeIntervalSince1970
        lastHandledWatchFallTimestamp = nowTs
        isWatchFallAlertPending = false
        let elderlyName = currentElderly?.fullName ?? "Lansia"
        
        // Increment today's fall count immediately before awaiting network calls
        recordFallIncidentForToday(countDelta: 1)
        let currentFallCount = Double(liveSimulatedFallCountToday)
        
        if !fromWatchBridge {
            writeSharedLocalWatchState(isPaired: isWatchPaired, code: nil, fallDetected: true, fallTimestamp: nowTs)
        }
        
        if !(fromWatchBridge && isWatchPaired) {
            let fallSyncItem = BackendHealthSampleSyncItemDTO(
                idempotency_key: "watch-fall-\(Int(now.timeIntervalSince1970))-\(UUID().uuidString.prefix(4))",
                metric: "fall_detection",
                value: currentFallCount,
                unit: "events",
                measured_at: EloraBackendAPIClient.isoString(from: now),
                source: "watch_app"
            )
            _ = try? await apiClient.syncHealthSamples([fallSyncItem])
        }
        
        await triggerEmergencyEvent(
            level: .level3EmergencySOS,
            eventType: .fallSuspected,
            detectionMethod: .deviceEvent,
            title: "Deteksi Jatuh pada Apple Watch Lansia",
            reason: "Sensor gerak Apple Watch mendeteksi benturan/jatuh ke-\(liveSimulatedFallCountToday) hari ini pada \(elderlyName). Segera periksa kondisi & lokasi.",
            source: "ELORA Watch (Sensor Deteksi Jatuh)",
            fromWatchBridge: fromWatchBridge
        )
    }
    
    func cancelWatchFallAlertAsFine(resetTodayCount: Bool = false) {
        isWatchFallAlertPending = false
        activeWatchVibrationBanner = nil
        if resetTodayCount {
            liveSimulatedFallCountToday = 0
        }
        if let fallIdx = healthSamples.firstIndex(where: { $0.metric == .fallDetection }) {
            healthSamples[fallIdx].numericValue = Double(liveSimulatedFallCountToday)
            healthSamples[fallIdx].isAnomaly = false
            healthSamples[fallIdx].anomalyReason = nil
        }
        writeSharedLocalWatchState(isPaired: isWatchPaired, code: nil, fallDetected: false)
        let now = Date()
        if resetTodayCount {
            let fallClearItem = BackendHealthSampleSyncItemDTO(
                idempotency_key: "watch-fall-clear-\(Int(now.timeIntervalSince1970))",
                metric: "fall_detection",
                value: 0,
                unit: "events",
                measured_at: EloraBackendAPIClient.isoString(from: now),
                source: "watch_app"
            )
            let client = apiClient
            Task {
                _ = try? await client.syncHealthSamples([fallClearItem])
            }
        }
        notifications.insert(
            AppNotificationItem(
                id: UUID(),
                title: "Deteksi Jatuh Dibatalkan (Lansia Aman)",
                body: "Lansia mengonfirmasi kondisi baik-baik saja pada Apple Watch.",
                category: "FALL_DETECTION",
                createdAt: now,
                isRead: false
            ),
            at: 0
        )
    }
    
    // MARK: - Emergency & Tiered Escalation Actions (ERD 3.4: emergency_events & escalation_logs)
    
    func buildEscalationChain(activeIndex: Int) -> [EscalationStep] {
        let now = Date()
        let resolvedUser1 = user1Name.isEmpty ? "Budi Santoso" : user1Name
        let watchTag = isWatchPaired ? " • Tersambung Watch" : ""
        
        var steps: [EscalationStep] = [
            EscalationStep(
                id: UUID(),
                tierOrder: 1,
                role: .primary,
                contactName: "\(resolvedUser1) (Pendamping Utama\(watchTag))",
                contactPhone: user1Phone.isEmpty ? currentUser.phone : user1Phone,
                channel: "push",
                status: activeIndex == 0 ? "sent" : (activeIndex > 0 ? "timeout" : "queued"),
                notifiedAt: activeIndex >= 0 ? now : nil,
                pushDeliveryFailed: false,
                retryCount: 0,
                isCurrentTier: activeIndex == 0
            )
        ]
        
        if hasConnectedSecondCaregiver {
            steps.append(
                EscalationStep(
                    id: UUID(),
                    tierOrder: 2,
                    role: .secondary,
                    contactName: "\(user2Name) (Pendamping Keluarga\(watchTag))",
                    contactPhone: user2Phone,
                    channel: "push",
                    status: activeIndex == 1 ? "sent" : (activeIndex > 1 ? "timeout" : "queued"),
                    notifiedAt: activeIndex >= 1 ? now : nil,
                    pushDeliveryFailed: false,
                    retryCount: 0,
                    isCurrentTier: activeIndex == 1
                )
            )
        }
        
        // Tier 3: Kontak Cadangan Lokal / Tetangga Terpercaya
        let neighborContacts = medicalID.backupContacts.filter { $0.category == .neighbor && $0.isActive }
        if neighborContacts.isEmpty {
            let trustedIdx = steps.count
            steps.append(
                EscalationStep(
                    id: UUID(),
                    tierOrder: trustedIdx + 1,
                    role: .trustedContact,
                    contactName: "Kontak Cadangan Lokal / Tetangga Terpercaya",
                    contactPhone: "",
                    channel: "call",
                    status: activeIndex >= trustedIdx ? "sent" : "queued",
                    notifiedAt: activeIndex >= trustedIdx ? now : nil,
                    pushDeliveryFailed: false,
                    retryCount: 0,
                    isCurrentTier: activeIndex == trustedIdx
                )
            )
        } else {
            for nc in neighborContacts {
                let trustedIdx = steps.count
                steps.append(
                    EscalationStep(
                        id: UUID(),
                        tierOrder: trustedIdx + 1,
                        role: .trustedContact,
                        contactName: "\(nc.name) (\(nc.relationshipOrNote.isEmpty ? "Tetangga" : nc.relationshipOrNote))",
                        contactPhone: nc.phone,
                        channel: "call",
                        status: activeIndex >= trustedIdx ? "sent" : "queued",
                        notifiedAt: activeIndex >= trustedIdx ? now : nil,
                        pushDeliveryFailed: false,
                        retryCount: 0,
                        isCurrentTier: activeIndex == trustedIdx
                    )
                )
            }
        }
        
        // Tier 4: Kontak Rumah Sakit Rujukan / Layanan Medis Darurat
        let hospitalContacts = medicalID.backupContacts.filter { $0.category == .hospital && $0.isActive }
        if let firstHosp = hospitalContacts.first {
            let medIdx = steps.count
            steps.append(
                EscalationStep(
                    id: UUID(),
                    tierOrder: medIdx + 1,
                    role: .medicalEmergency,
                    contactName: "\(firstHosp.name) (\(medicalID.preferredHospital))",
                    contactPhone: firstHosp.phone.isEmpty ? "112" : firstHosp.phone,
                    channel: "call",
                    status: activeIndex >= medIdx ? "sent" : "queued",
                    notifiedAt: activeIndex >= medIdx ? now : nil,
                    pushDeliveryFailed: false,
                    retryCount: 0,
                    isCurrentTier: activeIndex == medIdx
                )
            )
        } else {
            let medIdx = steps.count
            steps.append(
                EscalationStep(
                    id: UUID(),
                    tierOrder: medIdx + 1,
                    role: .medicalEmergency,
                    contactName: "IGD RS Rujukan (\(medicalID.preferredHospital)) / 112",
                    contactPhone: medicalID.preferredHospitalPhone.isEmpty ? "112" : medicalID.preferredHospitalPhone,
                    channel: "call",
                    status: activeIndex >= medIdx ? "sent" : "queued",
                    notifiedAt: activeIndex >= medIdx ? now : nil,
                    pushDeliveryFailed: false,
                    retryCount: 0,
                    isCurrentTier: activeIndex == medIdx
                )
            )
        }
        return steps
    }
    
    /// Trigger emergency event (Level 1, 2, or 3) and send directly to `POST /emergencies`
    func triggerEmergencyEvent(
        level: EmergencyLevel,
        eventType: EmergencyEventType? = nil,
        detectionMethod: EmergencyDetectionMethod? = nil,
        title: String,
        reason: String,
        source: String,
        fromWatchBridge: Bool = false
    ) async {
        let resolvedEventType: EmergencyEventType = eventType ?? {
            switch level {
            case .level1HealthCheck: return .healthAnomaly
            case .level2UrgentAssistance: return .manualHelp
            case .level3EmergencySOS: return .sos
            }
        }()
        
        let resolvedDetectionMethod: EmergencyDetectionMethod = detectionMethod ?? {
            switch resolvedEventType {
            case .sos, .manualHelp: return .manual
            case .fallSuspected, .unresponsive: return .deviceEvent
            case .healthAnomaly: return .personalizedAnomaly
            }
        }()
        
        // Anti-spam: block concurrent in-flight triggers, rapid repeat taps (<10s), or duplicate open incidents of the same type
        guard !inFlightEmergencyTypes.contains(resolvedEventType) else { return }
        if let lastTrigger = recentEmergencyTriggerTimes[resolvedEventType],
           Date().timeIntervalSince(lastTrigger) < 10.0 {
            return
        }
        if emergencyEvents.contains(where: {
            $0.eventType == resolvedEventType &&
            $0.state == .open &&
            abs($0.createdAt.timeIntervalSinceNow) < 10.0
        }) {
            return
        }
        inFlightEmergencyTypes.insert(resolvedEventType)
        recentEmergencyTriggerTimes[resolvedEventType] = Date()
        defer { inFlightEmergencyTypes.remove(resolvedEventType) }
        
        if apiConfig.simulateNetworkFailure {
            let offlineReceipt = EmergencyReceipt(
                eventId: UUID(),
                serverConfirmedAt: Date(),
                isDeliveredToServer: false,
                fallbackInstruction: "Koneksi jaringan terputus. Sinyal darurat disimpan di antrean offline. Segera hubungi nomor telepon darurat keluarga atau 112."
            )
            self.lastWatchSOSReceipt = offlineReceipt
            enqueueOfflineAction(
                actionType: "SOS_TRIGGER_\(level.rawValue)",
                payloadSummary: "\(title) dari \(source)"
            )
            statusBannerMessage = offlineReceipt.fallbackInstruction
            return
        }
        
        var createdServerEventId: Int? = nil
        // When triggered from Watch Bridge while Watch is paired, WatchBackendSyncService already POSTed /emergencies.
        // Skipping a second POST avoids creating duplicate server incidents for a single button press.
        if !(fromWatchBridge && isWatchPaired) {
            let idempKey = "\(resolvedEventType.rawValue)-\(Int(Date().timeIntervalSince1970))-\(UUID().uuidString.prefix(6))"
            if let remoteEvent = try? await apiClient.createEmergencyEvent(
                careRecipientId: apiConfig.careRecipientId,
                eventType: resolvedEventType.rawValue,
                severity: level.erdSeverity,
                detectionMethod: resolvedDetectionMethod.rawValue,
                description: "\(title): \(reason)",
                idempotencyKey: idempKey,
                location: latestLocation
            ) {
                createdServerEventId = remoteEvent.id
                isConnectedToBackend = true
            }
        }
        
        let receipt = EmergencyReceipt(
            eventId: UUID(),
            serverConfirmedAt: Date(),
            isDeliveredToServer: createdServerEventId != nil || (fromWatchBridge && isWatchPaired),
            fallbackInstruction: nil
        )
        self.lastWatchSOSReceipt = receipt
        
        let chain = buildEscalationChain(activeIndex: 0)
        let newEvent = EmergencyEvent(
            id: receipt.eventId,
            serverEventId: createdServerEventId,
            eventType: resolvedEventType,
            detectionMethod: resolvedDetectionMethod,
            level: level,
            triggerTitle: title,
            triggerReason: reason,
            triggeredFrom: source,
            createdAt: Date(),
            state: .open,
            acknowledgedBy: nil,
            acknowledgedAt: nil,
            resolvedBy: nil,
            resolvedAt: nil,
            resolutionNotes: nil,
            lastKnownLocation: latestLocation,
            escalationChain: chain,
            currentEscalationIndex: 0,
            elderlyRespondedFine: nil
        )
        
        emergencyEvents.insert(newEvent, at: 0)
        
        if level == .level1HealthCheck {
            activeWatchHealthCheckPrompt = newEvent
        }
        
        notifications.insert(
            AppNotificationItem(
                id: UUID(),
                title: "[\(level.shortBadge)] \(title)",
                body: "\(reason) • Dipicu dari \(source). Menunggu konfirmasi keluarga.",
                category: "EMERGENCY",
                priority: "critical",
                deliveryStatus: "sent",
                createdAt: Date(),
                isRead: false
            ),
            at: 0
        )
        
        if let createdServerEventId {
            notifiedServerEmergencyIds.insert(createdServerEventId)
        }
        
        let shouldStartCallRingtone = (level == .level3EmergencySOS || level == .level2UrgentAssistance)
        let incidentKey = "emg-\(resolvedEventType.rawValue)-\(createdServerEventId.map(String.init) ?? newEvent.id.uuidString)"
        
        if currentUser.notificationAuthorized {
            EloraNotificationAndHapticService.shared.scheduleImmediatePushNotification(
                title: "[\(level.shortBadge)] \(title)",
                body: "\(reason) • Dipicu dari \(source).",
                category: "EMERGENCY",
                isUrgent: true,
                deduplicationKey: incidentKey,
                startIncomingCallRingtone: shouldStartCallRingtone
            )
        } else if shouldStartCallRingtone {
            EloraNotificationAndHapticService.shared.startContinuousSOSRingtone(
                title: "[\(level.shortBadge)] \(title)",
                subtitle: "\(reason) • Dipicu dari \(source).",
                incidentKey: incidentKey
            )
        }
        activeWatchVibrationBanner = "Getaran Darurat Aktif • \(title)"
    }
    
    /// Lansia responds to Level 1 Health Check on Watch
    func respondToWatchHealthCheck(eventId: UUID, isFeelingFine: Bool) async {
        guard let idx = emergencyEvents.firstIndex(where: { $0.id == eventId }) else { return }
        emergencyEvents[idx].elderlyRespondedFine = isFeelingFine
        activeWatchHealthCheckPrompt = nil
        let elderlyName = currentElderly?.fullName ?? "Lansia"
        
        if isFeelingFine {
            applyHealthSimulationPreset(.normalLive, triggerAlertIfNeeded: false)
            resolveEvent(
                eventId: eventId,
                notes: "\(elderlyName) memilih 'Saya baik-baik saja' pada prompt Deteksi Kesehatan di Apple Watch."
            )
        } else {
            emergencyEvents[idx].level = .level2UrgentAssistance
            emergencyEvents[idx].triggerTitle = "Lansia Meminta Bantuan (Dari Deteksi Kesehatan)"
            emergencyEvents[idx].triggerReason = "\(elderlyName) memilih 'Butuh Bantuan' pada prompt Watch."
            notifications.insert(
                AppNotificationItem(
                    id: UUID(),
                    title: "[LVL 2 • MENDESAK] \(elderlyName) Membutuhkan Bantuan",
                    body: "Segera lakukan konfirmasi dan hubungi \(elderlyName).",
                    category: "EMERGENCY",
                    priority: "high",
                    createdAt: Date(),
                    isRead: false
                ),
                at: 0
            )
        }
    }
    
    /// Langkah konfirmasi keluarga (`POST /emergencies/{eventId}/acknowledge`)
    func acknowledgeEvent(eventId: UUID, asUser2: Bool = false) {
        guard let idx = emergencyEvents.firstIndex(where: { $0.id == eventId }) else { return }
        guard emergencyEvents[idx].state == .open else { return }
        
        let resolvedUser2 = user2Name.isEmpty ? "Siti Rahma" : user2Name
        let actorName: String
        let roleLabel: String
        if asUser2 || emergencyEvents[idx].currentEscalationIndex == 1 || activeCaregiverSlot == 2 {
            actorName = activeCaregiverSlot == 2 && !currentUser.fullName.isEmpty ? currentUser.fullName : resolvedUser2
            roleLabel = "Pendamping Keluarga"
        } else {
            actorName = currentUser.fullName.isEmpty ? (user1Name.isEmpty ? "Budi Santoso" : user1Name) : currentUser.fullName
            roleLabel = currentUser.role.rawValue
        }
        
        emergencyEvents[idx].state = .acknowledged
        emergencyEvents[idx].acknowledgedBy = "\(actorName) (\(roleLabel))"
        emergencyEvents[idx].acknowledgedAt = Date()
        
        let currentTier = emergencyEvents[idx].currentEscalationIndex
        if emergencyEvents[idx].escalationChain.indices.contains(currentTier) {
            emergencyEvents[idx].escalationChain[currentTier].status = "acknowledged"
            emergencyEvents[idx].escalationChain[currentTier].respondedAt = Date()
        }
        
        if let serverEventId = emergencyEvents[idx].serverEventId {
            let client = apiClient
            Task {
                _ = try? await client.acknowledgeEmergency(
                    eventId: String(serverEventId),
                    note: "Dikonfirmasi oleh \(actorName) (\(roleLabel))"
                )
            }
        }
        
        // Stop ringing alarm when acknowledged
        EloraNotificationAndHapticService.shared.stopContinuousSOSRingtone(clearIncidentKey: false)
        isSOSAlarmRinging = false
        
        notifications.insert(
            AppNotificationItem(
                id: UUID(),
                title: "Insiden Ditangani oleh \(actorName) (\(roleLabel))",
                body: "Status berubah menjadi Dikonfirmasi di server. Dering alarm dihentikan dan eskalasi otomatis ditahan sementara penanganan berlangsung.",
                category: "EMERGENCY",
                createdAt: Date(),
                isRead: false
            ),
            at: 0
        )
        
        showFeedback(
            type: .success,
            title: "Ditangani oleh \(actorName)",
            message: "\(actorName) (\(roleLabel)) telah mengonfirmasi siap menangani kejadian darurat ini."
        )
    }
    
    /// Separate Resolution step with mandatory notes (`POST /emergencies/{eventId}/resolve`)
    func resolveEvent(eventId: UUID, notes: String, showUserFeedback: Bool = true) {
        guard let idx = emergencyEvents.firstIndex(where: { $0.id == eventId }) else { return }
        let wasFallEvent = emergencyEvents[idx].eventType == .fallSuspected
        let actorName = currentUser.fullName.isEmpty ? "Caregiver" : currentUser.fullName
        let roleTag = activeCaregiverSlot == 2 ? "Pendamping Keluarga" : currentUser.role.rawValue
        if emergencyEvents[idx].acknowledgedBy == nil {
            emergencyEvents[idx].acknowledgedBy = "\(actorName) (\(roleTag))"
            emergencyEvents[idx].acknowledgedAt = Date()
        }
        emergencyEvents[idx].state = .resolved
        emergencyEvents[idx].resolvedBy = "\(actorName) (\(roleTag))"
        emergencyEvents[idx].resolvedAt = Date()
        let trimmedNote = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalNote = trimmedNote.isEmpty ? "Kondisi lansia telah diverifikasi aman oleh keluarga." : trimmedNote
        emergencyEvents[idx].resolutionNotes = finalNote
        
        if activeEmergencyEvents.isEmpty {
            EloraNotificationAndHapticService.shared.stopContinuousSOSRingtone(clearIncidentKey: true)
            isSOSAlarmRinging = false
            activeWatchVibrationBanner = nil
        }
        
        if wasFallEvent && !activeEmergencyEvents.contains(where: { $0.eventType == .fallSuspected }) {
            if let fallIdx = healthSamples.firstIndex(where: { $0.metric == .fallDetection }) {
                healthSamples[fallIdx].numericValue = Double(liveSimulatedFallCountToday)
                healthSamples[fallIdx].isAnomaly = false
                healthSamples[fallIdx].anomalyReason = nil
            }
            writeSharedLocalWatchState(isPaired: isWatchPaired, code: nil, fallDetected: false)
        }
        
        if let serverEventId = emergencyEvents[idx].serverEventId {
            let client = apiClient
            Task {
                _ = try? await client.resolveEmergency(
                    eventId: String(serverEventId),
                    resolutionNote: finalNote
                )
            }
        }
        
        if activeWatchHealthCheckPrompt?.id == eventId {
            activeWatchHealthCheckPrompt = nil
        }
        
        if showUserFeedback {
            showFeedback(
                type: .success,
                title: "Kejadian Darurat Diselesaikan",
                message: "Catatan penanganan oleh \(actorName) (\(roleTag)) berhasil disimpan dan status insiden telah ditutup."
            )
        }
    }
    
    /// Escalate timeout to next tier (Pendamping Utama -> Pendamping Keluarga -> Trusted Contact -> Emergency Medical)
    func escalateToNextTier(eventId: UUID) {
        guard let idx = emergencyEvents.firstIndex(where: { $0.id == eventId }) else { return }
        guard emergencyEvents[idx].state == .open else { return }
        
        let currentTier = emergencyEvents[idx].currentEscalationIndex
        let nextTier = min(currentTier + 1, emergencyEvents[idx].escalationChain.count - 1)
        emergencyEvents[idx].currentEscalationIndex = nextTier
        
        for i in emergencyEvents[idx].escalationChain.indices {
            emergencyEvents[idx].escalationChain[i].isCurrentTier = (i == nextTier)
            if i < nextTier {
                emergencyEvents[idx].escalationChain[i].status = "timeout"
            }
            if i == nextTier && emergencyEvents[idx].escalationChain[i].notifiedAt == nil {
                emergencyEvents[idx].escalationChain[i].notifiedAt = Date()
                emergencyEvents[idx].escalationChain[i].status = "sent"
            }
        }
        
        let contact = emergencyEvents[idx].escalationChain[nextTier].contactName
        let resolvedUser1 = user1Name.isEmpty ? "Budi Santoso" : user1Name
        let resolvedUser2 = user2Name.isEmpty ? "Pendamping Keluarga" : user2Name
        let isEscalatingToSecondCaregiver = (nextTier == 1 && hasConnectedSecondCaregiver)
        
        if isEscalatingToSecondCaregiver {
            // When primary caregiver cannot respond or does not respond, escalate notification to secondary family caregiver on their own account (do NOT swap the logged-in account)
            let elderlyTitle = currentElderly?.fullName ?? "Lansia"
            if currentUser.notificationAuthorized {
                EloraNotificationAndHapticService.shared.scheduleImmediatePushNotification(
                    title: "DARURAT DIALIHKAN KE \(resolvedUser2.uppercased())",
                    body: "\(resolvedUser1) tidak bisa merespons. \(resolvedUser2) (Pendamping Keluarga) kini siap menangani darurat \(elderlyTitle).",
                    category: "ESCALATION_USER2",
                    isUrgent: true,
                    deduplicationKey: "esc-user2-\(eventId.uuidString)"
                )
            }
            showFeedback(
                type: .warning,
                title: "Dialihkan ke \(resolvedUser2)!",
                message: "\(resolvedUser1) belum merespons. Darurat dialihkan ke \(resolvedUser2) (Pendamping Keluarga)."
            )
        } else {
            showFeedback(
                type: .warning,
                title: "Dialihkan ke Urutan #\(nextTier + 1)",
                message: "Notifikasi darurat kini dialihkan ke \(contact)."
            )
        }
        
        notifications.insert(
            AppNotificationItem(
                id: UUID(),
                title: isEscalatingToSecondCaregiver
                    ? "Pendamping Utama Tidak Merespons → Dialihkan ke \(resolvedUser2)"
                    : "Eskalasi Otomatis ke Urutan #\(nextTier + 1)",
                body: isEscalatingToSecondCaregiver
                    ? "\(resolvedUser1) tidak bisa atau belum merespons. Peringatan darurat langsung diterima oleh \(resolvedUser2) (Pendamping Keluarga) dan siap ditangani."
                    : "Belum ada konfirmasi dalam batas waktu. Notifikasi darurat dialihkan ke \(contact).",
                category: "ESCALATION",
                priority: "high",
                createdAt: Date(),
                isRead: false
            ),
            at: 0
        )
    }
    
    func simulatePushFailureAndRetry(eventId: UUID) {
        guard let idx = emergencyEvents.firstIndex(where: { $0.id == eventId }) else { return }
        let tier = emergencyEvents[idx].currentEscalationIndex
        emergencyEvents[idx].escalationChain[tier].pushDeliveryFailed = true
        emergencyEvents[idx].escalationChain[tier].status = "failed"
        emergencyEvents[idx].escalationChain[tier].retryCount += 1
    }
    
    // MARK: - Medication Actions (ERD 3.5: medications, medication_schedules, medication_intakes)
    
    func confirmMedication(id: UUID, status: MedicationConfirmationStatus, actor: String) {
        guard let idx = medications.firstIndex(where: { $0.id == id }) else { return }
        let wasTaken = medications[idx].status == .taken
        medications[idx].status = status
        medications[idx].confirmedAt = Date()
        medications[idx].confirmedBy = actor
        
        if status == .taken && !wasTaken && medications[idx].remainingStock > 0 {
            medications[idx].remainingStock -= 1
        }
        
        let isOffline = apiConfig.simulateWatchOffline || apiConfig.simulateNetworkFailure || deviceStatus.connectionState == .offline
        medications[idx].syncedWithServer = !isOffline
        
        if isOffline {
            enqueueOfflineAction(
                actionType: "MEDICATION_CONFIRM",
                payloadSummary: "\(medications[idx].medicineName) -> \(status.rawValue) oleh \(actor)",
                customKey: medications[idx].idempotencyKey
            )
        }
        
        let titleText = "Jadwal Obat: \(medications[idx].medicineName)"
        let bodyText = "Status \(status.rawValue) (\(medications[idx].timeString)) dikonfirmasi oleh \(actor)."
        notifications.insert(
            AppNotificationItem(
                id: UUID(),
                title: titleText,
                body: bodyText,
                category: "MEDICATION",
                createdAt: Date(),
                isRead: false
            ),
            at: 0
        )
        if currentUser.notificationAuthorized {
            EloraNotificationAndHapticService.shared.scheduleImmediatePushNotification(
                title: titleText,
                body: bodyText,
                category: "MEDICATION",
                isUrgent: false,
                deduplicationKey: "med-confirm-\(id.uuidString)"
            )
        }
        activeWatchVibrationBanner = nil
        
        if !isOffline, let intakeId = medications[idx].serverIntakeId {
            let apiStatus = status.erdStatus
            let confirmedByRole = actor.lowercased().contains("watch") ? "elderly" : "caregiver"
            let client = apiClient
            Task {
                try? await client.confirmMedicationIntake(
                    intakeId: String(intakeId),
                    status: apiStatus,
                    confirmedBy: confirmedByRole,
                    note: "Dikonfirmasi oleh \(actor)"
                )
            }
        }
    }
    
    func triggerMedicationScheduleAlert(id: UUID) {
        guard let med = medications.first(where: { $0.id == id }) else { return }
        let elderlyName = currentElderly?.fullName ?? "Lansia"
        let titleText = "Pengingat Jadwal Obat (\(med.timeString))"
        let bodyText = "Waktunya memberikan \(med.medicineName) (\(med.dosage)) untuk \(elderlyName)."
        
        notifications.insert(
            AppNotificationItem(
                id: UUID(),
                title: titleText,
                body: bodyText,
                category: "MEDICATION_ALARM",
                priority: "high",
                createdAt: Date(),
                isRead: false
            ),
            at: 0
        )
        if currentUser.notificationAuthorized {
            EloraNotificationAndHapticService.shared.scheduleImmediatePushNotification(
                title: titleText,
                body: bodyText,
                category: "MEDICATION_ALARM",
                isUrgent: true,
                deduplicationKey: "med-alarm-\(id.uuidString)"
            )
        }
    }
    
    func triggerMealScheduleAlert(id: UUID) {
        guard let meal = mealSchedules.first(where: { $0.id == id }) else { return }
        let elderlyName = currentElderly?.fullName ?? "Lansia"
        let titleText = "Pengingat \(meal.mealName) (\(meal.timeString))"
        let bodyText = "Jadwal \(meal.mealName) (\(meal.menuRecommendation)) untuk \(elderlyName) telah tiba."
        
        notifications.insert(
            AppNotificationItem(
                id: UUID(),
                title: titleText,
                body: bodyText,
                category: "MEAL_ALARM",
                createdAt: Date(),
                isRead: false
            ),
            at: 0
        )
        if currentUser.notificationAuthorized {
            EloraNotificationAndHapticService.shared.scheduleImmediatePushNotification(
                title: titleText,
                body: bodyText,
                category: "MEAL_ALARM",
                isUrgent: false,
                deduplicationKey: "meal-alarm-\(id.uuidString)"
            )
        }
    }
    
    func confirmMealSchedule(id: UUID, actor: String) {
        guard let idx = mealSchedules.firstIndex(where: { $0.id == id }) else { return }
        mealSchedules[idx].isCompleted = true
        mealSchedules[idx].confirmedAt = Date()
        activeWatchVibrationBanner = nil
        
        let mealName = mealSchedules[idx].mealName
        let menuDesc = mealSchedules[idx].menuRecommendation
        let elderlyName = currentElderly?.fullName ?? "Lansia"
        let titleText = "\(mealName) Selesai"
        let bodyText = "\(mealName) \(elderlyName) telah dikonfirmasi oleh \(actor)."
        notifications.insert(
            AppNotificationItem(
                id: UUID(),
                title: titleText,
                body: bodyText,
                category: "MEAL",
                createdAt: Date(),
                isRead: false
            ),
            at: 0
        )
        if currentUser.notificationAuthorized {
            EloraNotificationAndHapticService.shared.scheduleImmediatePushNotification(
                title: titleText,
                body: bodyText,
                category: "MEAL",
                isUrgent: false,
                deduplicationKey: "meal-confirm-\(id.uuidString)"
            )
        }
        
        let recipientId = apiConfig.careRecipientId
        let client = apiClient
        Task {
            _ = try? await client.createNutritionLog(
                careRecipientId: recipientId,
                mealType: mealName,
                description: menuDesc,
                reviewStatus: "within_recorded_guidance"
            )
        }
    }
    
    func addMedicationSchedule(
        name: String,
        dosage: String,
        timeString: String,
        instructions: String,
        prescribedBy: String,
        stock: Int,
        scheduledDate: Date = Date(),
        repeatDays: [Int] = [1, 2, 3, 4, 5, 6, 7],
        reminderEnabled: Bool = true
    ) {
        let newMed = MedicationSchedule(
            id: UUID(),
            medicineName: name,
            dosage: dosage,
            timeString: timeString,
            scheduledDate: scheduledDate,
            repeatDays: repeatDays,
            reminderEnabled: reminderEnabled,
            timeZoneIdentifier: TimeZone.current.identifier,
            instructions: instructions.isEmpty ? "Sesuai resep dokter. Jangan menggandakan dosis." : instructions,
            prescribedBy: prescribedBy.isEmpty ? "Dokter Keluarga" : prescribedBy,
            remainingStock: stock,
            refillThreshold: 5,
            status: .unconfirmed,
            confirmedAt: nil,
            confirmedBy: nil,
            syncedWithServer: !apiConfig.simulateNetworkFailure,
            idempotencyKey: "MED-\(UUID().uuidString.prefix(8))"
        )
        medications.append(newMed)
        
        if reminderEnabled {
            let elderlyName = currentElderly?.fullName ?? "Lansia"
            EloraNotificationAndHapticService.shared.scheduleCalendarTimeReminder(
                identifierPrefix: "MED-\(newMed.id.uuidString)",
                title: "Pengingat Jadwal Obat (\(timeString))",
                body: "Waktunya minum \(name) (\(dosage)) untuk \(elderlyName).",
                category: "MEDICATION_ALARM",
                timeString: timeString,
                repeatWeekdays: repeatDays
            )
        }
        
        let recipientId = apiConfig.careRecipientId
        let client = apiClient
        Task {
            if let created = try? await client.createMedication(
                careRecipientId: recipientId,
                name: name,
                dosage: dosage,
                instructions: newMed.instructions,
                stock: stock,
                scheduledTime: timeString
            ), let serverId = created.id {
                if let idx = self.medications.firstIndex(where: { $0.id == newMed.id }) {
                    self.medications[idx].serverMedicationId = serverId
                }
            }
        }
        
        showFeedback(
            type: apiConfig.simulateNetworkFailure ? .warning : .success,
            title: apiConfig.simulateNetworkFailure ? "Obat Disimpan Sementara" : "Jadwal Obat Berhasil Ditambahkan",
            message: apiConfig.simulateNetworkFailure
                ? "\(name) (\(timeString)) disimpan di perangkat dan akan disinkronkan saat internet kembali."
                : "Jadwal \(name) (\(dosage)) pukul \(timeString) berhasil disimpan."
        )
    }
    
    func updateMedicationSchedule(
        id: UUID,
        name: String,
        dosage: String,
        timeString: String,
        instructions: String,
        prescribedBy: String,
        stock: Int,
        scheduledDate: Date,
        repeatDays: [Int],
        reminderEnabled: Bool
    ) {
        guard let idx = medications.firstIndex(where: { $0.id == id }) else { return }
        medications[idx].medicineName = name
        medications[idx].dosage = dosage
        medications[idx].timeString = timeString
        medications[idx].instructions = instructions.isEmpty ? "Sesuai resep dokter." : instructions
        medications[idx].prescribedBy = prescribedBy.isEmpty ? "Dokter Keluarga" : prescribedBy
        medications[idx].remainingStock = stock
        medications[idx].scheduledDate = scheduledDate
        medications[idx].repeatDays = repeatDays
        medications[idx].reminderEnabled = reminderEnabled
        
        if reminderEnabled {
            let elderlyName = currentElderly?.fullName ?? "Lansia"
            EloraNotificationAndHapticService.shared.scheduleCalendarTimeReminder(
                identifierPrefix: "MED-\(id.uuidString)",
                title: "Pengingat Jadwal Obat (\(timeString))",
                body: "Waktunya minum \(name) (\(dosage)) untuk \(elderlyName).",
                category: "MEDICATION_ALARM",
                timeString: timeString,
                repeatWeekdays: repeatDays
            )
        } else {
            EloraNotificationAndHapticService.shared.removeCalendarTimeReminder(
                identifierPrefix: "MED-\(id.uuidString)"
            )
        }
        
        let serverMedId = medications[idx].serverMedicationId
        let updatedInstructions = medications[idx].instructions
        let client = apiClient
        Task {
            _ = try? await client.updateMedication(
                medicationId: serverMedId,
                name: name,
                dosage: dosage,
                instructions: updatedInstructions,
                stock: stock
            )
        }
        
        showFeedback(
            type: .success,
            title: "Jadwal Obat Berhasil Diperbarui",
            message: "Perubahan jadwal \(name) (\(timeString)) telah disimpan."
        )
    }
    
    func deleteMedicationSchedule(id: UUID) {
        guard let idx = medications.firstIndex(where: { $0.id == id }) else { return }
        let removedName = medications[idx].medicineName
        let serverMedId = medications[idx].serverMedicationId
        medications.remove(at: idx)
        
        EloraNotificationAndHapticService.shared.removeCalendarTimeReminder(
            identifierPrefix: "MED-\(id.uuidString)"
        )
        
        let client = apiClient
        Task {
            try? await client.deleteMedication(medicationId: serverMedId)
        }
        
        showFeedback(
            type: .info,
            title: "Jadwal Obat Dihapus",
            message: "\(removedName) telah dihapus dari daftar jadwal obat."
        )
    }
    
    // MARK: - Meal Schedule CRUD & Calendar Reminder Actions
    
    func addMealSchedule(
        mealName: String,
        timeString: String,
        menuRecommendation: String,
        notes: String = "",
        scheduledDate: Date = Date(),
        repeatDays: [Int] = [1, 2, 3, 4, 5, 6, 7],
        reminderEnabled: Bool = true
    ) {
        let newMeal = MealSchedule(
            id: UUID(),
            mealName: mealName,
            timeString: timeString,
            scheduledDate: scheduledDate,
            repeatDays: repeatDays,
            reminderEnabled: reminderEnabled,
            menuRecommendation: menuRecommendation.isEmpty ? "Menu makanan sehat seimbang" : menuRecommendation,
            notes: notes,
            isCompleted: false,
            confirmedAt: nil
        )
        mealSchedules.append(newMeal)
        
        if reminderEnabled {
            let elderlyName = currentElderly?.fullName ?? "Lansia"
            EloraNotificationAndHapticService.shared.scheduleCalendarTimeReminder(
                identifierPrefix: "MEAL-\(newMeal.id.uuidString)",
                title: "Pengingat Jadwal Makan (\(timeString))",
                body: "Waktunya \(mealName) (\(newMeal.menuRecommendation)) untuk \(elderlyName).",
                category: "MEAL_ALARM",
                timeString: timeString,
                repeatWeekdays: repeatDays
            )
        }
        
        let recipientId = apiConfig.careRecipientId
        let client = apiClient
        Task {
            if let created = try? await client.createNutritionLog(
                careRecipientId: recipientId,
                mealType: mealName,
                description: "\(newMeal.menuRecommendation) (\(timeString))",
                reviewStatus: "within_recorded_guidance"
            ) {
                if let idx = self.mealSchedules.firstIndex(where: { $0.id == newMeal.id }) {
                    self.mealSchedules[idx].serverLogId = created.id
                }
            }
        }
        
        showFeedback(
            type: .success,
            title: "Jadwal Makan Berhasil Ditambahkan",
            message: "Jadwal \(mealName) pukul \(timeString) berhasil disimpan."
        )
    }
    
    func updateMealSchedule(
        id: UUID,
        mealName: String,
        timeString: String,
        menuRecommendation: String,
        notes: String,
        scheduledDate: Date,
        repeatDays: [Int],
        reminderEnabled: Bool
    ) {
        guard let idx = mealSchedules.firstIndex(where: { $0.id == id }) else { return }
        mealSchedules[idx].mealName = mealName
        mealSchedules[idx].timeString = timeString
        mealSchedules[idx].menuRecommendation = menuRecommendation.isEmpty ? "Menu makanan sehat seimbang" : menuRecommendation
        mealSchedules[idx].notes = notes
        mealSchedules[idx].scheduledDate = scheduledDate
        mealSchedules[idx].repeatDays = repeatDays
        mealSchedules[idx].reminderEnabled = reminderEnabled
        
        if reminderEnabled {
            let elderlyName = currentElderly?.fullName ?? "Lansia"
            EloraNotificationAndHapticService.shared.scheduleCalendarTimeReminder(
                identifierPrefix: "MEAL-\(id.uuidString)",
                title: "Pengingat Jadwal Makan (\(timeString))",
                body: "Waktunya \(mealName) (\(mealSchedules[idx].menuRecommendation)) untuk \(elderlyName).",
                category: "MEAL_ALARM",
                timeString: timeString,
                repeatWeekdays: repeatDays
            )
        } else {
            EloraNotificationAndHapticService.shared.removeCalendarTimeReminder(
                identifierPrefix: "MEAL-\(id.uuidString)"
            )
        }
        
        let recipientId = apiConfig.careRecipientId
        let updatedMenu = mealSchedules[idx].menuRecommendation
        let client = apiClient
        Task {
            _ = try? await client.createNutritionLog(
                careRecipientId: recipientId,
                mealType: mealName,
                description: "Jadwal diperbarui: \(updatedMenu) (\(timeString))",
                reviewStatus: "within_recorded_guidance"
            )
        }
        
        showFeedback(
            type: .success,
            title: "Jadwal Makan Berhasil Diperbarui",
            message: "Perubahan jadwal \(mealName) (\(timeString)) telah disimpan."
        )
    }
    
    func deleteMealSchedule(id: UUID) {
        let removedName = mealSchedules.first(where: { $0.id == id })?.mealName ?? "Jadwal makan"
        mealSchedules.removeAll { $0.id == id }
        EloraNotificationAndHapticService.shared.removeCalendarTimeReminder(
            identifierPrefix: "MEAL-\(id.uuidString)"
        )
        showFeedback(
            type: .info,
            title: "Jadwal Makan Dihapus",
            message: "\(removedName) telah dihapus dari daftar."
        )
    }
    
    /// Checks if any scheduled medication or meal matches the current day & time (HH:mm) and fires a reminder alert
    func checkAndTriggerDueReminders(for date: Date = Date()) {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        let currentHHMM = formatter.string(from: date)
        
        for med in medications where med.reminderEnabled && med.status == .unconfirmed && med.isScheduled(for: date) {
            if med.timeString.hasPrefix(currentHHMM) {
                triggerMedicationScheduleAlert(id: med.id)
            }
        }
        for meal in mealSchedules where meal.reminderEnabled && !meal.isCompleted && meal.isScheduled(for: date) {
            if meal.timeString.hasPrefix(currentHHMM) {
                triggerMealScheduleAlert(id: meal.id)
            }
        }
    }
    
    // MARK: - Edit Elderly Profile & Full CRUD Medical Data + Backup Contacts (ERD 3.1, 3.4 & 3.6)
    
    func updateElderlyProfile(
        fullName: String,
        nickname: String,
        dateOfBirth: Date,
        gender: String,
        phone: String,
        relationship: String,
        timezone: String,
        bloodType: String,
        preferredHospital: String,
        preferredHospitalPhone: String? = nil,
        preferredHospitalAddress: String? = nil,
        criticalNotes: String? = nil,
        primaryDoctorName: String? = nil,
        insuranceOrBPJSNumber: String? = nil
    ) {
        keepElderlyProfileFieldsEmptyUntilEdited = false
        if elderlyProfiles.indices.contains(selectedElderlyIndex) {
            elderlyProfiles[selectedElderlyIndex].fullName = fullName
            elderlyProfiles[selectedElderlyIndex].nickname = nickname
            elderlyProfiles[selectedElderlyIndex].dateOfBirth = dateOfBirth
            elderlyProfiles[selectedElderlyIndex].gender = gender
            elderlyProfiles[selectedElderlyIndex].phone = phone
            elderlyProfiles[selectedElderlyIndex].relationship = relationship
            elderlyProfiles[selectedElderlyIndex].timezone = timezone
        }
        
        medicalID.fullName = fullName
        medicalID.dateOfBirth = dateOfBirth
        medicalID.bloodType = bloodType
        medicalID.preferredHospital = preferredHospital
        if let preferredHospitalPhone { medicalID.preferredHospitalPhone = preferredHospitalPhone }
        if let preferredHospitalAddress { medicalID.preferredHospitalAddress = preferredHospitalAddress }
        if let criticalNotes { medicalID.criticalNotes = criticalNotes }
        if let primaryDoctorName { medicalID.primaryDoctorName = primaryDoctorName }
        if let insuranceOrBPJSNumber { medicalID.insuranceOrBPJSNumber = insuranceOrBPJSNumber }
        medicalID.lastUpdated = Date()
        
        // Also update hospital backup contact name if one exists
        if let hospIdx = medicalID.backupContacts.firstIndex(where: { $0.category == .hospital }) {
            medicalID.backupContacts[hospIdx].name = "IGD 24 Jam — \(preferredHospital)"
            if let preferredHospitalPhone, !preferredHospitalPhone.isEmpty {
                medicalID.backupContacts[hospIdx].phone = preferredHospitalPhone
            }
            if let preferredHospitalAddress, !preferredHospitalAddress.isEmpty {
                medicalID.backupContacts[hospIdx].addressOrDetail = preferredHospitalAddress
            }
        }
        rebuildMedicalSummaryStringsAndSyncToBackend()
        
        let recipientId = elderlyProfiles.indices.contains(selectedElderlyIndex)
            ? elderlyProfiles[selectedElderlyIndex].serverCareRecipientId
            : apiConfig.careRecipientId
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let birthDateString = dateFormatter.string(from: dateOfBirth)
        let client = apiClient
        
        Task {
            _ = try? await client.updateCareRecipient(
                careRecipientId: recipientId,
                fullName: fullName,
                birthDateString: birthDateString,
                gender: gender,
                phone: phone,
                timezone: timezone
            )
        }
        
        notifications.insert(
            AppNotificationItem(
                id: UUID(),
                title: "Profil & Data Medis Lansia Diperbarui",
                body: "Data profil \(fullName), Golongan Darah (\(bloodType)), dan RS Rujukan (\(preferredHospital)) berhasil disimpan.",
                category: "PROFILE",
                createdAt: Date(),
                isRead: false
            ),
            at: 0
        )
        
        showFeedback(
            type: .success,
            title: "Profil Lansia Berhasil Disimpan",
            message: "Data profil dan rujukan medis untuk \(fullName) telah diperbarui."
        )
    }
    
    func updateMedicalHospitalAndNotes(
        bloodType: String,
        preferredHospital: String,
        preferredHospitalPhone: String,
        preferredHospitalAddress: String,
        primaryDoctorName: String,
        insuranceOrBPJSNumber: String,
        criticalNotes: String
    ) {
        medicalID.bloodType = bloodType
        medicalID.preferredHospital = preferredHospital
        medicalID.preferredHospitalPhone = preferredHospitalPhone
        medicalID.preferredHospitalAddress = preferredHospitalAddress
        medicalID.primaryDoctorName = primaryDoctorName
        medicalID.insuranceOrBPJSNumber = insuranceOrBPJSNumber
        medicalID.criticalNotes = criticalNotes
        medicalID.lastUpdated = Date()
        
        if let hospIdx = medicalID.backupContacts.firstIndex(where: { $0.category == .hospital }) {
            medicalID.backupContacts[hospIdx].name = "IGD 24 Jam — \(preferredHospital)"
            if !preferredHospitalPhone.isEmpty {
                medicalID.backupContacts[hospIdx].phone = preferredHospitalPhone
            }
            if !preferredHospitalAddress.isEmpty {
                medicalID.backupContacts[hospIdx].addressOrDetail = preferredHospitalAddress
            }
        }
        rebuildMedicalSummaryStringsAndSyncToBackend()
    }
    
    // MARK: - CRUD Alergi Lansia (ERD 3.6: medical_allergies)
    
    func addMedicalAllergy(substance: String, reaction: String, severityNote: String) {
        let trimmed = substance.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            showFeedback(type: .error, title: "Gagal Menambah Alergi", message: "Nama zat, obat, atau makanan pemicu alergi wajib diisi.")
            return
        }
        let newItem = MedicalAllergyItem(
            id: UUID(),
            substance: trimmed,
            reaction: reaction.trimmingCharacters(in: .whitespacesAndNewlines),
            severityNote: severityNote.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        medicalID.allergyItems.append(newItem)
        rebuildMedicalSummaryStringsAndSyncToBackend()
        showFeedback(type: .success, title: "Alergi Berhasil Ditambahkan", message: "Alergi terhadap \(trimmed) telah dicatat pada Kartu Medis.")
    }
    
    func updateMedicalAllergy(id: UUID, substance: String, reaction: String, severityNote: String) {
        guard let idx = medicalID.allergyItems.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = substance.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            showFeedback(type: .error, title: "Gagal Memperbarui Alergi", message: "Nama zat, obat, atau makanan pemicu alergi wajib diisi.")
            return
        }
        medicalID.allergyItems[idx].substance = trimmed
        medicalID.allergyItems[idx].reaction = reaction.trimmingCharacters(in: .whitespacesAndNewlines)
        medicalID.allergyItems[idx].severityNote = severityNote.trimmingCharacters(in: .whitespacesAndNewlines)
        rebuildMedicalSummaryStringsAndSyncToBackend()
        showFeedback(type: .success, title: "Data Alergi Berhasil Diperbarui", message: "Perubahan alergi \(trimmed) telah disimpan.")
    }
    
    func deleteMedicalAllergy(id: UUID) {
        let removedName = medicalID.allergyItems.first(where: { $0.id == id })?.substance ?? "Alergi"
        medicalID.allergyItems.removeAll { $0.id == id }
        rebuildMedicalSummaryStringsAndSyncToBackend()
        showFeedback(type: .info, title: "Alergi Dihapus", message: "\(removedName) telah dihapus dari Kartu Medis.")
    }
    
    // MARK: - CRUD Riwayat Kondisi Medis Lansia (ERD 3.6: medical_conditions)
    
    func addMedicalCondition(name: String, notes: String, isActive: Bool = true) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            showFeedback(type: .error, title: "Gagal Menambah Kondisi Medis", message: "Nama kondisi medis atau riwayat penyakit wajib diisi.")
            return
        }
        let newItem = MedicalConditionItem(
            id: UUID(),
            name: trimmed,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            isActive: isActive
        )
        medicalID.conditionItems.append(newItem)
        rebuildMedicalSummaryStringsAndSyncToBackend()
        showFeedback(type: .success, title: "Kondisi Medis Berhasil Ditambahkan", message: "\(trimmed) berhasil dicatat pada Kartu Medis.")
    }
    
    func updateMedicalCondition(id: UUID, name: String, notes: String, isActive: Bool = true) {
        guard let idx = medicalID.conditionItems.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            showFeedback(type: .error, title: "Gagal Memperbarui Kondisi Medis", message: "Nama kondisi medis atau riwayat penyakit wajib diisi.")
            return
        }
        medicalID.conditionItems[idx].name = trimmed
        medicalID.conditionItems[idx].notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        medicalID.conditionItems[idx].isActive = isActive
        rebuildMedicalSummaryStringsAndSyncToBackend()
        showFeedback(type: .success, title: "Kondisi Medis Berhasil Diperbarui", message: "Perubahan riwayat \(trimmed) telah disimpan.")
    }
    
    func deleteMedicalCondition(id: UUID) {
        let removedName = medicalID.conditionItems.first(where: { $0.id == id })?.name ?? "Kondisi medis"
        medicalID.conditionItems.removeAll { $0.id == id }
        rebuildMedicalSummaryStringsAndSyncToBackend()
        showFeedback(type: .info, title: "Kondisi Medis Dihapus", message: "\(removedName) telah dihapus dari Kartu Medis.")
    }
    
    // MARK: - CRUD Kontak Cadangan & Darurat (Tetangga, Rumah Sakit, Kerabat — ERD 3.4: emergency_contacts)
    
    func addBackupEmergencyContact(
        name: String,
        phone: String,
        category: BackupContactCategory,
        relationshipOrNote: String,
        addressOrDetail: String,
        escalationOrder: Int? = nil
    ) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPhone = phone.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            showFeedback(type: .error, title: "Gagal Menambah Kontak", message: "Nama kontak cadangan wajib diisi.")
            return
        }
        
        let newItem = BackupEmergencyContactItem(
            id: UUID(),
            name: trimmedName,
            phone: trimmedPhone.isEmpty ? "-" : trimmedPhone,
            category: category,
            relationshipOrNote: relationshipOrNote.trimmingCharacters(in: .whitespacesAndNewlines),
            addressOrDetail: addressOrDetail.trimmingCharacters(in: .whitespacesAndNewlines),
            escalationOrder: escalationOrder ?? category.defaultEscalationTier,
            isActive: true
        )
        medicalID.backupContacts.append(newItem)
        rebuildMedicalSummaryStringsAndSyncToBackend()
        showFeedback(type: .success, title: "Kontak Cadangan Berhasil Ditambahkan", message: "\(trimmedName) telah ditambahkan ke daftar kontak darurat.")
    }
    
    func updateBackupEmergencyContact(
        id: UUID,
        name: String,
        phone: String,
        category: BackupContactCategory,
        relationshipOrNote: String,
        addressOrDetail: String,
        escalationOrder: Int,
        isActive: Bool = true
    ) {
        guard let idx = medicalID.backupContacts.firstIndex(where: { $0.id == id }) else { return }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            showFeedback(type: .error, title: "Gagal Memperbarui Kontak", message: "Nama kontak cadangan wajib diisi.")
            return
        }
        medicalID.backupContacts[idx].name = trimmedName
        medicalID.backupContacts[idx].phone = phone.trimmingCharacters(in: .whitespacesAndNewlines)
        medicalID.backupContacts[idx].category = category
        medicalID.backupContacts[idx].relationshipOrNote = relationshipOrNote.trimmingCharacters(in: .whitespacesAndNewlines)
        medicalID.backupContacts[idx].addressOrDetail = addressOrDetail.trimmingCharacters(in: .whitespacesAndNewlines)
        medicalID.backupContacts[idx].escalationOrder = escalationOrder
        medicalID.backupContacts[idx].isActive = isActive
        rebuildMedicalSummaryStringsAndSyncToBackend()
        showFeedback(type: .success, title: "Kontak Cadangan Berhasil Diperbarui", message: "Perubahan data kontak \(trimmedName) telah disimpan.")
    }
    
    func deleteBackupEmergencyContact(id: UUID) {
        let removedName = medicalID.backupContacts.first(where: { $0.id == id })?.name ?? "Kontak cadangan"
        medicalID.backupContacts.removeAll { $0.id == id }
        rebuildMedicalSummaryStringsAndSyncToBackend()
        showFeedback(type: .info, title: "Kontak Cadangan Dihapus", message: "\(removedName) telah dihapus dari daftar kontak darurat.")
    }
    
    private func rebuildMedicalSummaryStringsAndSyncToBackend() {
        medicalID.allergies = medicalID.allergyItems.map { $0.formattedSummary }
        medicalID.medicalConditions = medicalID.conditionItems.map { $0.formattedSummary }
        medicalID.routineMedications = medications.map { "\($0.medicineName) (\($0.dosage) • \($0.timeString))" }
        
        var allContacts: [String] = caregiverRelationships.map { rel in
            "\(rel.caregiverName) — \(rel.relationship)"
        }
        for bc in medicalID.backupContacts where bc.isActive {
            allContacts.append(bc.formattedSummary)
        }
        medicalID.emergencyContacts = allContacts
        medicalID.lastUpdated = Date()
        
        // Refresh escalation chain on any active open emergency events so new backup contacts take effect immediately
        for idx in emergencyEvents.indices where emergencyEvents[idx].state == .open {
            let activeTier = emergencyEvents[idx].currentEscalationIndex
            emergencyEvents[idx].escalationChain = buildEscalationChain(activeIndex: activeTier)
        }
        
        let recipientId = apiConfig.careRecipientId
        let blood = medicalID.bloodType
        let hosp = medicalID.preferredHospital
        let notes = medicalID.criticalNotes
        let conds = medicalID.conditionItems
        let allergs = medicalID.allergyItems
        let backups = medicalID.backupContacts
        let client = apiClient
        
        Task {
            _ = try? await client.updateMedicalID(
                careRecipientId: recipientId,
                bloodType: blood,
                preferredHospital: hosp,
                emergencyNotes: notes,
                conditions: conds,
                allergies: allergs,
                backupContacts: backups
            )
        }
    }
    
    // MARK: - Safe Zone & Journey Actions (ERD 3.3: safe_zones & journeys)
    
    func toggleSafeZone(id: UUID) {
        guard let idx = safeZones.firstIndex(where: { $0.id == id }) else { return }
        safeZones[idx].isActive.toggle()
    }
    
    func addSafeZone(name: String, radiusMeters: Double) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            showFeedback(type: .error, title: "Gagal Menambah Area Aman", message: "Nama lokasi Area Aman wajib diisi terlebih dahulu.")
            return
        }
        let baseLat = latestLocation?.latitude ?? -7.2575
        let baseLng = latestLocation?.longitude ?? 112.7521
        let newZone = SafeZone(
            id: UUID(),
            careRecipientId: apiConfig.careRecipientId,
            name: trimmedName,
            latitude: baseLat,
            longitude: baseLng,
            radiusMeters: radiusMeters,
            isActive: true,
            notifyOnExit: true,
            notifyOnEnter: true
        )
        safeZones.append(newZone)
        
        let recipientId = apiConfig.careRecipientId
        let client = apiClient
        Task {
            if let created = try? await client.createSafeZone(
                careRecipientId: recipientId,
                name: trimmedName,
                latitude: newZone.latitude,
                longitude: newZone.longitude,
                radiusMeters: Int(radiusMeters)
            ), let serverId = created.id {
                if let idx = self.safeZones.firstIndex(where: { $0.id == newZone.id }) {
                    self.safeZones[idx].serverSafeZoneId = serverId
                }
            }
        }
        
        showFeedback(
            type: .success,
            title: "Area Aman Berhasil Ditambahkan",
            message: "Zona aman \(trimmedName) (radius \(Int(radiusMeters))m) kini aktif memantau."
        )
    }
    
    func deleteSafeZone(id: UUID) {
        let removedName = safeZones.first(where: { $0.id == id })?.name ?? "Area Aman"
        let serverId = safeZones.first(where: { $0.id == id })?.serverSafeZoneId
        safeZones.removeAll { $0.id == id }
        if let serverId {
            let client = apiClient
            Task {
                try? await client.deleteSafeZone(safeZoneId: serverId)
            }
        }
        showFeedback(type: .info, title: "Area Aman Dihapus", message: "\(removedName) telah dihapus.")
    }
    
    func startJourney(title: String, destination: String?, startedBy: String) {
        let now = Date()
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedTitle = trimmedTitle.isEmpty ? "Perjalanan Lansia" : trimmedTitle
        let trimmedDestination = destination?.trimmingCharacters(in: .whitespacesAndNewlines)
        activeJourney = ActiveJourney(
            id: UUID(),
            careRecipientId: apiConfig.careRecipientId,
            title: resolvedTitle,
            destinationName: trimmedDestination ?? resolvedTitle,
            startedAt: now,
            endedAt: nil,
            startedBy: startedBy,
            status: "active",
            isActive: true
        )
        if isWatchPaired {
            updateAutomaticWatchLocationOnPaired(pushToServer: true)
        }
        writeSharedLocalWatchState(isPaired: isWatchPaired, code: isWatchPaired ? nil : currentWatchPairingCode)
        
        let elderlyName = currentElderly?.fullName ?? "Lansia"
        let destText = (trimmedDestination?.isEmpty == false) ? trimmedDestination! : resolvedTitle
        notifications.insert(
            AppNotificationItem(
                id: UUID(),
                title: "Perjalanan Dimulai: \(destText)",
                body: "Pemantauan perjalanan \(elderlyName) menuju \(destText) telah diaktifkan oleh \(startedBy). GPS Apple Watch memantau secara otomatis.",
                category: "PERJALANAN",
                createdAt: now,
                isRead: false
            ),
            at: 0
        )
        
        let recipientId = apiConfig.careRecipientId
        let client = apiClient
        Task {
            if let dto = try? await client.startJourney(careRecipientId: recipientId, destinationLabel: destText) {
                self.activeJourney?.serverJourneyId = dto.id
            }
        }
        
        showFeedback(
            type: .success,
            title: "Perjalanan Berhasil Dimulai",
            message: "Pemantauan perjalanan \"\(resolvedTitle)\" untuk \(elderlyName) sedang aktif."
        )
    }
    
    func endActiveJourney(endedBy: String = "Keluarga") {
        let serverId = activeJourney?.serverJourneyId
        let finishedTitle = activeJourney?.destinationName ?? activeJourney?.title ?? "Perjalanan Lansia"
        let now = Date()
        let endTs = now.timeIntervalSince1970
        lastHandledWatchEndJourneyTimestamp = endTs
        
        activeJourney?.isActive = false
        activeJourney?.status = "completed"
        activeJourney?.endedAt = now
        activeJourney = nil
        
        writeSharedLocalWatchState(
            isPaired: isWatchPaired,
            code: isWatchPaired ? nil : currentWatchPairingCode,
            endJourneyTimestamp: endTs
        )
        
        let elderlyName = currentElderly?.fullName ?? "Lansia"
        notifications.insert(
            AppNotificationItem(
                id: UUID(),
                title: "Perjalanan Selesai: \(finishedTitle)",
                body: "Perjalanan \(elderlyName) (\(finishedTitle)) telah diakhiri dengan aman oleh \(endedBy).",
                category: "PERJALANAN",
                createdAt: now,
                isRead: false
            ),
            at: 0
        )
        if currentUser.notificationAuthorized {
            EloraNotificationAndHapticService.shared.scheduleImmediatePushNotification(
                title: "Perjalanan Selesai dengan Aman",
                body: "Perjalanan \(elderlyName) menuju \(finishedTitle) telah diakhiri oleh \(endedBy).",
                category: "JOURNEY_COMPLETED",
                isUrgent: false,
                deduplicationKey: "journey-end-\(finishedTitle)"
            )
        }
        
        if let serverId {
            let client = apiClient
            Task {
                try? await client.updateJourneyStatus(journeyId: serverId, status: "completed")
            }
        }
        
        showFeedback(
            type: .success,
            title: "Perjalanan Selesai dengan Aman",
            message: "Pemantauan perjalanan \"\(finishedTitle)\" telah diakhiri."
        )
    }
    
    func resolveAllActiveEmergenciesFromDevConsole() {
        let openIds = activeEmergencyEvents.map(\.id)
        for id in openIds {
            resolveEvent(eventId: id, notes: "Diselesaikan melalui Halaman Developer & Simulasi ELORA.")
        }
        isWatchFallAlertPending = false
        activeWatchHealthCheckPrompt = nil
        activeWatchVibrationBanner = nil
        liveSimulatedFallCountToday = 0
        if let fallIdx = healthSamples.firstIndex(where: { $0.metric == .fallDetection }) {
            healthSamples[fallIdx].numericValue = 0
            healthSamples[fallIdx].isAnomaly = false
            healthSamples[fallIdx].anomalyReason = nil
        }
        applyHealthSimulationPreset(.normalLive, triggerAlertIfNeeded: false)
        EloraNotificationAndHapticService.shared.clearAllDeliveredAndPendingNotifications()
    }
    
    // MARK: - Smart Nutrition & OCR Evaluation (ERD 3.5: nutrition_guidelines & nutrition_logs)
    
    func simulateFoodLabelOCRScan(productName: String, sodiumMg: Int, sugarGrams: Double, hasCompleteLabel: Bool) {
        let evaluation: FoodScanEvaluation
        let reason: String
        
        if !hasCompleteLabel {
            evaluation = .needsConfirmation
            reason = "Informasi nilai gizi pada kemasan tidak lengkap. Disarankan konfirmasi kepada dokter atau ahli gizi sebelum dikonsumsi rutin."
        } else if sodiumMg > 400 || sugarGrams > 10 {
            evaluation = .needsAttention
            reason = "Natrium (\(sodiumMg) mg) atau Gula (\(String(format: "%.1f", sugarGrams)) g) melebihi batas per sajian pada panduan rendah garam/gula yang tercatat. Bukan diagnosis medis."
        } else {
            evaluation = .aligned
            reason = "Kandungan natrium (\(sodiumMg) mg) dan gula (\(String(format: "%.1f", sugarGrams)) g) sesuai dengan panduan nutrisi terverifikasi yang tercatat di server."
        }
        
        let item = ScannedFoodItem(
            id: UUID(),
            productName: productName,
            scannedTextSummary: hasCompleteLabel ? "OCR Label: Natrium \(sodiumMg)mg, Gula \(String(format: "%.1f", sugarGrams))g" : "OCR Label: Data natrium/gula tidak terbaca jelas",
            sodiumMg: hasCompleteLabel ? sodiumMg : nil,
            sugarGrams: hasCompleteLabel ? sugarGrams : nil,
            evaluation: evaluation,
            evaluationReason: reason,
            scannedAt: Date()
        )
        scannedFoods.insert(item, at: 0)
        
        let recipientId = apiConfig.careRecipientId
        let client = apiClient
        Task {
            if let created = try? await client.createNutritionLog(
                careRecipientId: recipientId,
                mealType: "other",
                description: "\(productName) — \(item.scannedTextSummary)",
                reviewStatus: evaluation.erdReviewStatus,
                waterGlasses: 0,
                sodiumMg: hasCompleteLabel ? sodiumMg : nil
            ) {
                let entry = NutritionLogEntry(
                    id: UUID(),
                    serverLogId: created.id,
                    mealType: "Pemindaian Kemasan",
                    description: created.description,
                    reviewStatus: created.review_status ?? evaluation.erdReviewStatus,
                    loggedAt: Date(),
                    waterGlasses: 0
                )
                self.nutritionLogs.insert(entry, at: 0)
            }
        }
    }
    
    // MARK: - Digital Medical ID Audit (ERD 3.6: medical_profiles & audit_logs)
    
    func switchMedicalIDAccessMode(_ mode: MedicalIDAccessMode) {
        medicalIDAccessMode = mode
        if mode == .emergencyAccess {
            let actor = currentUser.fullName.isEmpty ? "Caregiver" : currentUser.fullName
            let log = EmergencyAuditLog(
                id: UUID(),
                accessedBy: "\(actor) (Mode Darurat Terbatas)",
                accessedAt: Date(),
                reason: "Akses cepat informasi vital Medical ID (Diaudit otomatis di server)"
            )
            medicalID.emergencyAuditLogs.insert(log, at: 0)
            let recipientId = apiConfig.careRecipientId
            let client = apiClient
            Task {
                _ = try? await client.fetchEmergencyMedicalSummary(careRecipientId: recipientId)
            }
        }
    }
    
    // MARK: - Offline Queue & Idempotency (Watch & iOS Sync)
    
    func enqueueOfflineAction(actionType: String, payloadSummary: String, customKey: String? = nil) {
        let key = customKey ?? "IDEMP-\(UUID().uuidString.prefix(12))"
        guard !offlineQueue.contains(where: { $0.idempotencyKey == key && !$0.isSynced }) else { return }
        
        let item = OfflineSyncQueueItem(
            id: UUID(),
            idempotencyKey: key,
            actionType: actionType,
            payloadSummary: payloadSummary,
            createdAt: Date(),
            retryCount: 0,
            isSynced: false
        )
        offlineQueue.insert(item, at: 0)
    }
    
    func flushOfflineQueueIfPossible() async {
        guard !apiConfig.simulateNetworkFailure,
              !apiConfig.simulateWatchOffline,
              deviceStatus.connectionState == .online else { return }
        
        for i in offlineQueue.indices {
            offlineQueue[i].isSynced = true
        }
        for i in medications.indices {
            medications[i].syncedWithServer = true
        }
        deviceStatus.lastSyncTime = Date()
    }
}
