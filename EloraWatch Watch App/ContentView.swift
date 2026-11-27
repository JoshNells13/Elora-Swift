import SwiftUI
import UserNotifications
#if os(watchOS)
import WatchKit
#endif

// MARK: - Watch Backend Sync Service (Connected to Live Backend API http://localhost:8000/api/v1 & Cross-Simulator Sync)

enum WatchSimulationPresetMode: String, CaseIterable {
    case normalLive = "Normal (Sensor Aktif)"
    case morningWalk = "Jalan Pagi (Aktif)"
    case resting = "Istirahat Tenang"
    case tachycardiaHypoxia = "Anomali Jantung & SpO2"
    case highBloodPressure = "Tensi & Stres Tinggi"
    
    var shortTitle: String {
        switch self {
        case .normalLive: return "Normal"
        case .morningWalk: return "Jalan Pagi"
        case .resting: return "Istirahat"
        case .tachycardiaHypoxia: return "Anomali Vital"
        case .highBloodPressure: return "Tensi Tinggi"
        }
    }
}

struct WatchLiveMetricsState {
    var recipientName: String = "Lansia"
    var heartRate: Int = 74
    var spO2: Int = 98
    var stressScore: Int = 32
    var sleepHours: Double = 7.2
    var stepsCount: Int = 3120
    var isConnected: Bool = false
    var isWatchPaired: Bool = false
    var activePairingCode: String? = nil
    var presetMode: WatchSimulationPresetMode = .normalLive
    var addressName: String = "Rumah Lansia (Area Aman)"
    var activeJourneyDestination: String? = nil
    var activeJourneyId: Int? = nil
}

struct WatchLocalBridgeSnapshot {
    var isPaired: Bool
    var code: String?
    var presetRaw: String?
    var heartRate: Int?
    var spO2: Int?
    var stressScore: Int?
    var sleepHours: Double?
    var steps: Int?
    var fallDetected: Bool?
    var clearEmergencyTimestamp: TimeInterval?
    var addressName: String?
    var activeJourneyDestination: String?
    var endJourneyTimestamp: TimeInterval?
}

final class WatchBackendSyncService {
    static let shared = WatchBackendSyncService()
    
    var baseURLString: String = "http://localhost:8000/api/v1"
    var careRecipientId: Int = 1
    var deviceId: Int = 1
    var deviceUuid: String = "7c9d9e7e-4a40-4e4f-9b64-5f5d2a0c7e11"
    var bearerToken: String = ""
    
    private let sharedSyncFilePath = "/tmp/elora_watch_pairing_sync.json"
    
    private let isoFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()
    
    private init() {}
    
    func readSharedLocalPairingState() -> WatchLocalBridgeSnapshot? {
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: sharedSyncFilePath)),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let isPaired = json["isPaired"] as? Bool else {
            return nil
        }
        return WatchLocalBridgeSnapshot(
            isPaired: isPaired,
            code: json["code"] as? String,
            presetRaw: json["presetRaw"] as? String,
            heartRate: json["heartRate"] as? Int,
            spO2: json["spO2"] as? Int,
            stressScore: json["stressScore"] as? Int,
            sleepHours: json["sleepHours"] as? Double,
            steps: json["steps"] as? Int,
            fallDetected: json["fallDetected"] as? Bool,
            clearEmergencyTimestamp: json["clearEmergencyTimestamp"] as? TimeInterval,
            addressName: json["addressName"] as? String,
            activeJourneyDestination: json["activeJourneyDestination"] as? String,
            endJourneyTimestamp: json["endJourneyTimestamp"] as? TimeInterval
        )
    }
    
    func writeSharedLocalPairingState(
        isPaired: Bool,
        code: String?,
        presetRaw: String? = nil,
        heartRate: Int? = nil,
        spO2: Int? = nil,
        stressScore: Int? = nil,
        sleepHours: Double? = nil,
        steps: Int? = nil,
        fallDetected: Bool? = nil,
        fallTimestamp: TimeInterval? = nil,
        sosTimestamp: TimeInterval? = nil,
        needAssistanceTimestamp: TimeInterval? = nil,
        clearEmergencyTimestamp: TimeInterval? = nil,
        handGestureRaw: String? = nil,
        handGestureTimestamp: TimeInterval? = nil,
        clearActiveJourney: Bool = false,
        endJourneyTimestamp: TimeInterval? = nil
    ) {
        var payload: [String: Any] = [:]
        if let existingData = try? Data(contentsOf: URL(fileURLWithPath: sharedSyncFilePath)),
           let existingJson = try? JSONSerialization.jsonObject(with: existingData) as? [String: Any] {
            payload = existingJson
        }
        payload["isPaired"] = isPaired
        payload["updatedAt"] = Date().timeIntervalSince1970
        if let code {
            payload["code"] = code
        } else if isPaired {
            payload.removeValue(forKey: "code")
        }
        if let presetRaw { payload["presetRaw"] = presetRaw }
        if let heartRate { payload["heartRate"] = heartRate }
        if let spO2 { payload["spO2"] = spO2 }
        if let stressScore { payload["stressScore"] = stressScore }
        if let sleepHours { payload["sleepHours"] = sleepHours }
        if let steps { payload["steps"] = steps }
        if let fallDetected { payload["fallDetected"] = fallDetected }
        if let fallTimestamp { payload["fallTimestamp"] = fallTimestamp }
        if let sosTimestamp { payload["sosTimestamp"] = sosTimestamp }
        if let needAssistanceTimestamp { payload["needAssistanceTimestamp"] = needAssistanceTimestamp }
        if let clearEmergencyTimestamp { payload["clearEmergencyTimestamp"] = clearEmergencyTimestamp }
        if let handGestureRaw { payload["handGestureRaw"] = handGestureRaw }
        if let handGestureTimestamp { payload["handGestureTimestamp"] = handGestureTimestamp }
        if clearActiveJourney {
            payload.removeValue(forKey: "activeJourneyDestination")
        }
        if let endJourneyTimestamp {
            payload["endJourneyTimestamp"] = endJourneyTimestamp
        }
        
        if let data = try? JSONSerialization.data(withJSONObject: payload) {
            try? data.write(to: URL(fileURLWithPath: sharedSyncFilePath), options: .atomic)
        }
    }
    
    func ensureAuthenticated() async {
        guard bearerToken.isEmpty,
              let loginURL = URL(string: "\(baseURLString)/auth/login") else { return }
        var req = URLRequest(url: loginURL)
        req.httpMethod = "POST"
        req.timeoutInterval = 10.0
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = [
            "email": "caregiver@elora.health",
            "password": "password123",
            "device_name": "ELORA Apple Watch"
        ]
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        if let (data, response) = try? await URLSession.shared.data(for: req),
           let http = response as? HTTPURLResponse,
           (200...299).contains(http.statusCode),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let dataObj = json["data"] as? [String: Any],
               let token = (dataObj["token"] as? String) ?? (dataObj["access_token"] as? String) {
                self.bearerToken = token
            } else if let token = (json["token"] as? String) ?? (json["access_token"] as? String) {
                self.bearerToken = token
            }
        }
    }
    
    func connectAndFetchLatestWatchState() async -> WatchLiveMetricsState {
        var state = WatchLiveMetricsState()
        
        if let local = readSharedLocalPairingState() {
            state.isConnected = true
            state.isWatchPaired = local.isPaired
            state.activePairingCode = local.code
            if let presetRaw = local.presetRaw,
               let preset = WatchSimulationPresetMode(rawValue: presetRaw) {
                state.presetMode = preset
            }
            if let hr = local.heartRate { state.heartRate = hr }
            if let spo2 = local.spO2 { state.spO2 = spo2 }
            if let stress = local.stressScore { state.stressScore = stress }
            if let sleep = local.sleepHours { state.sleepHours = sleep }
            if let steps = local.steps { state.stepsCount = steps }
        }
        
        await ensureAuthenticated()
        
        if let dashURL = URL(string: "\(baseURLString)/care-recipients/\(careRecipientId)/dashboard") {
            var req = URLRequest(url: dashURL)
            req.httpMethod = "GET"
            req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            req.timeoutInterval = 8.0
            req.setValue("application/json", forHTTPHeaderField: "Accept")
            if !bearerToken.isEmpty {
                req.setValue("Bearer \(bearerToken)", forHTTPHeaderField: "Authorization")
            }
            if let (data, response) = try? await URLSession.shared.data(for: req),
               let http = response as? HTTPURLResponse,
               (200...299).contains(http.statusCode),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let dataObj = json["data"] as? [String: Any] {
                state.isConnected = true
                if let cr = dataObj["care_recipient"] as? [String: Any],
                   let fullName = cr["full_name"] as? String {
                    state.recipientName = fullName
                }
                if readSharedLocalPairingState()?.heartRate == nil,
                   let healthLatest = dataObj["health_latest"] as? [String: Any] {
                    if let val = extractDouble(from: healthLatest["heart_rate"]) {
                        state.heartRate = Int(val)
                    }
                    if let val = extractDouble(from: healthLatest["spo2"]) {
                        state.spO2 = Int(val)
                    }
                    if let val = extractDouble(from: healthLatest["stress_level"]) {
                        state.stressScore = Int(val)
                    }
                    if let val = extractDouble(from: healthLatest["sleep_duration"]) {
                        state.sleepHours = val
                    }
                    if let val = extractDouble(from: healthLatest["steps"]) {
                        state.stepsCount = Int(val)
                    }
                }
            }
        }
        
        if let devURL = URL(string: "\(baseURLString)/care-recipients/\(careRecipientId)/devices") {
            var req = URLRequest(url: devURL)
            req.httpMethod = "GET"
            req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            req.timeoutInterval = 8.0
            req.setValue("application/json", forHTTPHeaderField: "Accept")
            if !bearerToken.isEmpty {
                req.setValue("Bearer \(bearerToken)", forHTTPHeaderField: "Authorization")
            }
            if let (data, response) = try? await URLSession.shared.data(for: req),
               let http = response as? HTTPURLResponse,
               (200...299).contains(http.statusCode),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let devicesArr = json["data"] as? [[String: Any]],
               let firstDev = devicesArr.first {
                state.isConnected = true
                if let id = firstDev["id"] as? Int {
                    self.deviceId = id
                }
                if let uuid = firstDev["device_uuid"] as? String, !uuid.isEmpty {
                    self.deviceUuid = uuid
                }
                let connStatus = (firstDev["connection_status"] as? String ?? "offline").lowercased()
                let modelId = firstDev["model_identifier"] as? String ?? ""
                
                if readSharedLocalPairingState() == nil {
                    if connStatus == "online" {
                        state.isWatchPaired = true
                        state.activePairingCode = nil
                    } else {
                        state.isWatchPaired = false
                        if modelId.hasPrefix("PAIR:") {
                            let codePart = String(modelId.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                            if codePart.count == 6 {
                                state.activePairingCode = codePart
                            }
                        }
                    }
                }
            }
        }
        
        return state
    }
    
    func publishPairingCodeFromWatch(code: String) async {
        writeSharedLocalPairingState(isPaired: false, code: code)
        await ensureAuthenticated()
        guard let regURL = URL(string: "\(baseURLString)/devices/register") else { return }
        
        var regReq = URLRequest(url: regURL)
        regReq.httpMethod = "POST"
        regReq.timeoutInterval = 8.0
        regReq.setValue("application/json", forHTTPHeaderField: "Accept")
        regReq.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !bearerToken.isEmpty {
            regReq.setValue("Bearer \(bearerToken)", forHTTPHeaderField: "Authorization")
        }
        
        let payload: [String: Any] = [
            "care_recipient_id": careRecipientId,
            "device_uuid": deviceUuid,
            "platform": "watchos",
            "device_name": "Apple Watch Series 9",
            "model_identifier": "PAIR:\(code)",
            "pairing_mode": "family_setup",
            "capabilities": [
                ["key": "heart_rate", "is_supported": true, "permission_status": "granted"],
                ["key": "spo2", "is_supported": true, "permission_status": "granted"],
                ["key": "fall_detection", "is_supported": true, "permission_status": "granted"],
                ["key": "location", "is_supported": true, "permission_status": "granted"],
                ["key": "sleep", "is_supported": true, "permission_status": "granted"]
            ]
        ]
        regReq.httpBody = try? JSONSerialization.data(withJSONObject: payload)
        if let (data, _) = try? await URLSession.shared.data(for: regReq),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let dataObj = json["data"] as? [String: Any],
           let id = dataObj["id"] as? Int {
            self.deviceId = id
        }
        
        if let statusURL = URL(string: "\(baseURLString)/devices/\(deviceId)/status") {
            var stReq = URLRequest(url: statusURL)
            stReq.httpMethod = "PATCH"
            stReq.timeoutInterval = 8.0
            stReq.setValue("application/json", forHTTPHeaderField: "Accept")
            stReq.setValue("application/json", forHTTPHeaderField: "Content-Type")
            if !bearerToken.isEmpty {
                stReq.setValue("Bearer \(bearerToken)", forHTTPHeaderField: "Authorization")
            }
            stReq.httpBody = try? JSONSerialization.data(withJSONObject: ["connection_status": "offline"])
            _ = try? await URLSession.shared.data(for: stReq)
        }
    }
    
    private func extractDouble(from raw: Any?) -> Double? {
        guard let obj = raw as? [String: Any] else { return nil }
        if let d = obj["value"] as? Double { return d }
        if let i = obj["value"] as? Int { return Double(i) }
        if let s = obj["value"] as? String, let d = Double(s) { return d }
        return nil
    }
    
    func sendEmergencyEvent(eventType: String, severity: String, detectionMethod: String, description: String) async -> Bool {
        await ensureAuthenticated()
        guard let url = URL(string: "\(baseURLString)/emergencies") else { return false }
        let nowISO = isoFormatter.string(from: Date())
        let idempKey = "\(eventType)-watch-\(Int(Date().timeIntervalSince1970))"
        let payload: [String: Any] = [
            "care_recipient_id": careRecipientId,
            "device_uuid": deviceUuid,
            "event_type": eventType,
            "severity": severity,
            "detection_method": detectionMethod,
            "triggered_at": nowISO,
            "idempotency_key": idempKey,
            "description": description,
            "location": [
                "latitude": -7.2575,
                "longitude": 112.7521,
                "accuracy_m": 10.0,
                "recorded_at": nowISO
            ]
        ]
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 10.0
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !bearerToken.isEmpty {
            request.setValue("Bearer \(bearerToken)", forHTTPHeaderField: "Authorization")
        }
        request.setValue(idempKey, forHTTPHeaderField: "Idempotency-Key")
        request.httpBody = try? JSONSerialization.data(withJSONObject: payload)
        
        if let (_, response) = try? await URLSession.shared.data(for: request),
           let http = response as? HTTPURLResponse {
            return (200...299).contains(http.statusCode)
        }
        return false
    }
    
    func syncWatchHealthMetrics(
        heartRate: Int,
        spO2: Int,
        stressScore: Int = 32,
        sleepHours: Double = 7.2,
        fallDetected: Bool = false
    ) async -> Bool {
        await ensureAuthenticated()
        guard let url = URL(string: "\(baseURLString)/health/sync") else { return false }
        let nowISO = isoFormatter.string(from: Date())
        let ts = Int(Date().timeIntervalSince1970)
        var samples: [[String: Any]] = [
            [
                "idempotency_key": "hr-watch-\(ts)",
                "metric": "heart_rate",
                "value": heartRate,
                "unit": "bpm",
                "measured_at": nowISO,
                "source": "watch_app"
            ],
            [
                "idempotency_key": "spo2-watch-\(ts)",
                "metric": "spo2",
                "value": spO2,
                "unit": "%",
                "measured_at": nowISO,
                "source": "watch_app"
            ],
            [
                "idempotency_key": "stress-watch-\(ts)",
                "metric": "stress_level",
                "value": stressScore,
                "unit": "skor",
                "measured_at": nowISO,
                "source": "watch_app"
            ],
            [
                "idempotency_key": "sleep-watch-\(ts)",
                "metric": "sleep_duration",
                "value": sleepHours,
                "unit": "hours",
                "measured_at": nowISO,
                "source": "watch_app"
            ]
        ]
        if fallDetected {
            samples.append([
                "idempotency_key": "fall-watch-\(ts)",
                "metric": "fall_detection",
                "value": 1,
                "unit": "events",
                "measured_at": nowISO,
                "source": "watch_app"
            ])
        }
        let payload: [String: Any] = [
            "device_uuid": deviceUuid,
            "samples": samples
        ]
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 10.0
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !bearerToken.isEmpty {
            request.setValue("Bearer \(bearerToken)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try? JSONSerialization.data(withJSONObject: payload)
        
        if let (_, response) = try? await URLSession.shared.data(for: request),
           let http = response as? HTTPURLResponse {
            return (200...299).contains(http.statusCode)
        }
        return false
    }
}

// MARK: - Original Warm Orange High-Contrast Palette for Elderly Watch Readability

private enum WatchHighContrastPalette {
    static let background = Color(red: 0.99, green: 0.98, blue: 0.96)     // Warm cream background
    static let inkPrimary = Color(red: 0.08, green: 0.09, blue: 0.12)     // #14171F (Ultra dark charcoal)
    static let inkSecondary = Color(red: 0.28, green: 0.30, blue: 0.35)   // #474D59 (High-contrast slate)
    static let brandOrange = Color(red: 0.91, green: 0.36, blue: 0.02)    // #E85C05 (Original Warm Brand Orange)
    static let brandOrangeSoft = Color(red: 1.00, green: 0.94, blue: 0.88) // Soft warm orange card
    static let cardBorder = Color(red: 0.93, green: 0.75, blue: 0.58)     // Defined warm card border
    static let dangerRed = Color(red: 0.84, green: 0.09, blue: 0.14)      // #D61724 (Deep emergency red)
    static let dangerRedSoft = Color(red: 1.00, green: 0.92, blue: 0.92)  // #FFEBEB
    static let safeGreen = Color(red: 0.06, green: 0.54, blue: 0.25)      // #0F8A40 (High-contrast green)
    static let safeGreenSoft = Color(red: 0.90, green: 0.98, blue: 0.92)  // #E6FAE8
}

// MARK: - ELORA Watch App View (Responsive, Clean & Elderly-Friendly)

struct ContentView: View {
    @State private var currentTab: Int = 0
    @State private var showingSOSConfirm = false
    @State private var sosSent = false
    @State private var needAssistanceSent = false
    @State private var recipientName: String = "Lansia"
    @State private var heartRateBPM: Int = 74
    @State private var spO2Percent: Int = 98
    @State private var stressScore: Int = 32
    @State private var sleepHours: Double = 7.2
    @State private var stepsCount: Int = 3140
    @State private var activePresetMode: WatchSimulationPresetMode = .normalLive
    @State private var isServerConnected: Bool = false
    @State private var isWatchPairedWithPhone: Bool = false
    @State private var didNotifyPairingOnce: Bool = false
    @State private var lastHandledClearEmergencyTs: TimeInterval = Date().timeIntervalSince1970
    @State private var lastWatchNotificationTimes: [String: Date] = [:]
    @State private var isWatchSOSRinging: Bool = false
    @State private var randomPairingCode: String = String(format: "%06d", Int.random(in: 100000...999999))
    @State private var codeCountdown: Int = 30
    @State private var isHealthAnomalyDetected = false
    @State private var isFallDetectedAlert = false
    @State private var fallAlertSentToFamily = false
    @State private var activeBannerMessage: String?
    
    private var stressLabel: String {
        stressScore <= 40 ? "Tenang" : (stressScore <= 70 ? "Sedang" : "Tinggi")
    }
    
    private var formattedSpacedCode: String {
        let chars = Array(randomPairingCode)
        guard chars.count == 6 else { return randomPairingCode }
        return "\(String(chars[0...2])) \(String(chars[3...5]))"
    }
    
    var body: some View {
        ZStack {
            WatchHighContrastPalette.background.ignoresSafeArea()
            
            VStack(spacing: 4) {
                topWatchHeaderBar
                
                if !isWatchPairedWithPhone {
                    watchUnpairedCodePage
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                } else if currentTab == 0 {
                    watchSOSMainPage
                        .transition(.opacity)
                } else if currentTab == 1 {
                    watchHealthDetectionPage
                        .transition(.opacity)
                } else {
                    watchFallDetectionPage
                        .transition(.opacity)
                }
            }
        }
        .environment(\.colorScheme, .light)
        .onAppear {
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
            Task {
                if let local = WatchBackendSyncService.shared.readSharedLocalPairingState() {
                    self.isWatchPairedWithPhone = local.isPaired
                    if let c = local.code, c.count == 6 {
                        self.randomPairingCode = c
                    }
                    if let presetRaw = local.presetRaw,
                       let preset = WatchSimulationPresetMode(rawValue: presetRaw) {
                        self.activePresetMode = preset
                    }
                    if let hr = local.heartRate { self.heartRateBPM = hr }
                    if let spo2 = local.spO2 { self.spO2Percent = spo2 }
                    if let stress = local.stressScore { self.stressScore = stress }
                    if let sleep = local.sleepHours { self.sleepHours = sleep }
                    if let steps = local.steps { self.stepsCount = steps }
                } else {
                    await WatchBackendSyncService.shared.publishPairingCodeFromWatch(code: self.randomPairingCode)
                }
                
                let state = await WatchBackendSyncService.shared.connectAndFetchLatestWatchState()
                self.recipientName = state.recipientName
                self.heartRateBPM = state.heartRate
                self.spO2Percent = state.spO2
                self.stressScore = state.stressScore
                self.sleepHours = state.sleepHours
                self.stepsCount = state.stepsCount
                self.activePresetMode = state.presetMode
                self.isServerConnected = state.isConnected
                if state.isWatchPaired != self.isWatchPairedWithPhone {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        self.isWatchPairedWithPhone = state.isWatchPaired
                    }
                }
            }
        }
        .task {
            var tickCount = 0
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 500_000_000)
                tickCount += 1
                
                if isWatchSOSRinging && tickCount % 4 == 0 {
                    #if os(watchOS)
                    WKInterfaceDevice.current().play(.retry)
                    #endif
                }
                
                if let local = WatchBackendSyncService.shared.readSharedLocalPairingState() {
                    if let clearTs = local.clearEmergencyTimestamp, clearTs > self.lastHandledClearEmergencyTs {
                        self.lastHandledClearEmergencyTs = clearTs
                        self.sosSent = false
                        self.needAssistanceSent = false
                        self.isWatchSOSRinging = false
                        self.isFallDetectedAlert = false
                        self.fallAlertSentToFamily = false
                        self.lastWatchNotificationTimes.removeValue(forKey: "watch-sos")
                        self.lastWatchNotificationTimes.removeValue(forKey: "watch-need-assist")
                        self.lastWatchNotificationTimes.removeValue(forKey: "watch-fall")
                        self.activeBannerMessage = "SOS Dimatikan (Kondisi Aman)"
                    }
                    
                    if local.isPaired != self.isWatchPairedWithPhone {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            self.isWatchPairedWithPhone = local.isPaired
                        }
                        if local.isPaired {
                            if !self.didNotifyPairingOnce {
                                self.didNotifyPairingOnce = true
                                triggerWatchVibrationAndNotification(
                                    title: "Tersambung ke HP Keluarga",
                                    body: "Apple Watch berhasil dipasangkan. Sensor vital kini mengalir otomatis ke HP.",
                                    dedupKey: "watch-paired-once"
                                )
                            }
                        } else {
                            self.didNotifyPairingOnce = false
                            if let newCode = local.code, newCode.count == 6 {
                                self.randomPairingCode = newCode
                                self.codeCountdown = 30
                            } else {
                                regenerateStandaloneWatchCode()
                            }
                        }
                    } else if !local.isPaired, let c = local.code, c.count == 6, c != self.randomPairingCode {
                        self.randomPairingCode = c
                    }
                    
                    if local.isPaired {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            if let presetRaw = local.presetRaw,
                               let preset = WatchSimulationPresetMode(rawValue: presetRaw) {
                                self.activePresetMode = preset
                                self.isHealthAnomalyDetected = (preset == .tachycardiaHypoxia || preset == .highBloodPressure)
                            }
                            if let hr = local.heartRate { self.heartRateBPM = hr }
                            if let spo2 = local.spO2 { self.spO2Percent = spo2 }
                            if let stress = local.stressScore { self.stressScore = stress }
                            if let sleep = local.sleepHours { self.sleepHours = sleep }
                            if let steps = local.steps { self.stepsCount = steps }
                        }
                    }
                }
                
                if tickCount % 2 == 0, !isWatchPairedWithPhone {
                    if codeCountdown > 1 {
                        codeCountdown -= 1
                    } else {
                        regenerateStandaloneWatchCode()
                    }
                }
                
                if tickCount % 6 == 0 {
                    let state = await WatchBackendSyncService.shared.connectAndFetchLatestWatchState()
                    if state.isConnected {
                        self.isServerConnected = true
                        self.recipientName = state.recipientName
                        if WatchBackendSyncService.shared.readSharedLocalPairingState() == nil,
                           state.isWatchPaired != self.isWatchPairedWithPhone {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                self.isWatchPairedWithPhone = state.isWatchPaired
                            }
                            if state.isWatchPaired && !self.didNotifyPairingOnce {
                                self.didNotifyPairingOnce = true
                                triggerWatchVibrationAndNotification(
                                    title: "Tersambung ke HP Keluarga",
                                    body: "Apple Watch berhasil dipasangkan dengan aplikasi ELORA di HP.",
                                    dedupKey: "watch-paired-once"
                                )
                            } else if !state.isWatchPaired {
                                self.didNotifyPairingOnce = false
                                regenerateStandaloneWatchCode()
                            }
                        }
                    }
                }
            }
        }
    }
    
    private func regenerateStandaloneWatchCode() {
        var next = String(format: "%06d", Int.random(in: 100000...999999))
        while next == randomPairingCode {
            next = String(format: "%06d", Int.random(in: 100000...999999))
        }
        withAnimation(.easeInOut(duration: 0.2)) {
            randomPairingCode = next
            codeCountdown = 30
        }
        let codeToPublish = next
        Task {
            await WatchBackendSyncService.shared.publishPairingCodeFromWatch(code: codeToPublish)
        }
    }
    
    private func applyWatchSimulationScenario(_ preset: WatchSimulationPresetMode) {
        withAnimation(.easeInOut(duration: 0.22)) {
            activePresetMode = preset
            switch preset {
            case .normalLive:
                heartRateBPM = Int.random(in: 73...77)
                spO2Percent = 98
                stressScore = 31
                isHealthAnomalyDetected = false
            case .morningWalk:
                heartRateBPM = Int.random(in: 95...101)
                spO2Percent = 97
                stressScore = 42
                stepsCount += 45
                isHealthAnomalyDetected = false
            case .resting:
                heartRateBPM = Int.random(in: 62...65)
                spO2Percent = 99
                stressScore = 18
                isHealthAnomalyDetected = false
            case .tachycardiaHypoxia:
                heartRateBPM = 119
                spO2Percent = 91
                stressScore = 79
                isHealthAnomalyDetected = true
            case .highBloodPressure:
                heartRateBPM = 98
                spO2Percent = 96
                stressScore = 78
                isHealthAnomalyDetected = true
            }
        }
        
        WatchBackendSyncService.shared.writeSharedLocalPairingState(
            isPaired: true,
            code: nil,
            presetRaw: preset.rawValue,
            heartRate: heartRateBPM,
            spO2: spO2Percent,
            stressScore: stressScore,
            sleepHours: sleepHours,
            steps: stepsCount
        )
        
        let hr = heartRateBPM
        let spo2 = spO2Percent
        let stress = stressScore
        let sleep = sleepHours
        let isAnom = (preset == .tachycardiaHypoxia || preset == .highBloodPressure)
        
        triggerWatchVibrationAndNotification(
            title: "Sensor: \(preset.shortTitle)",
            body: "Jantung \(hr) BPM • SpO2 \(spo2)% otomatis dikirim ke HP.",
            dedupKey: "watch-preset-\(preset.shortTitle)"
        )
        
        Task {
            _ = await WatchBackendSyncService.shared.syncWatchHealthMetrics(
                heartRate: hr,
                spO2: spo2,
                stressScore: stress,
                sleepHours: sleep
            )
            if isAnom {
                _ = await WatchBackendSyncService.shared.sendEmergencyEvent(
                    eventType: "health_anomaly",
                    severity: "health_check",
                    detectionMethod: "personalized_anomaly",
                    description: "Deteksi Kesehatan Apple Watch (\(preset.shortTitle)): \(hr) BPM, SpO2 \(spo2)%, Stres \(stress)."
                )
            }
        }
    }
    
    // MARK: - 0. Layar Kode Penyambungan Apple Watch
    
    private var watchUnpairedCodePage: some View {
        ScrollView {
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    ZStack {
                        Circle()
                            .fill(WatchHighContrastPalette.brandOrangeSoft)
                            .frame(width: 24, height: 24)
                        Image(systemName: "applewatch.radiowaves.left.and.right")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(WatchHighContrastPalette.brandOrange)
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Sambungkan ke HP")
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .foregroundStyle(WatchHighContrastPalette.inkPrimary)
                        Text("Ketik kode ini di HP:")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(WatchHighContrastPalette.inkSecondary)
                    }
                    Spacer()
                }
                .padding(.horizontal, 2)
                
                VStack(spacing: 4) {
                    Text(formattedSpacedCode)
                        .font(.system(size: 21, weight: .black, design: .monospaced))
                        .foregroundStyle(WatchHighContrastPalette.inkPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .padding(.vertical, 6)
                        .padding(.horizontal, 10)
                        .frame(maxWidth: .infinity)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(WatchHighContrastPalette.brandOrange, lineWidth: 1.5)
                        )
                    
                    HStack(spacing: 4) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 9, weight: .bold))
                        Text("Berubah dalam \(codeCountdown) dtk")
                            .font(.system(size: 9, weight: .bold))
                    }
                    .foregroundStyle(WatchHighContrastPalette.brandOrange)
                }
                .padding(7)
                .background(WatchHighContrastPalette.brandOrangeSoft)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(WatchHighContrastPalette.cardBorder, lineWidth: 1)
                )
                
                Button {
                    regenerateStandaloneWatchCode()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 10, weight: .bold))
                        Text("Acak Kode Baru")
                            .font(.system(size: 10, weight: .black, design: .rounded))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(WatchHighContrastPalette.brandOrange)
                    .foregroundStyle(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 6)
        }
    }
    
    // MARK: - Top Header & Responsive 3-Tab Switcher
    
    private var topWatchHeaderBar: some View {
        VStack(spacing: 4) {
            HStack(spacing: 5) {
                Image("AppLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 15, height: 15)
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                Text("ELORA")
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundStyle(WatchHighContrastPalette.brandOrange)
                Spacer()
                HStack(spacing: 4) {
                    Circle()
                        .fill(isWatchPairedWithPhone ? WatchHighContrastPalette.safeGreen : WatchHighContrastPalette.dangerRed)
                        .frame(width: 6, height: 6)
                    Text(isWatchPairedWithPhone ? recipientName.components(separatedBy: " ").prefix(2).joined(separator: " ") : "Belum Sambung")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(isWatchPairedWithPhone ? WatchHighContrastPalette.inkPrimary : WatchHighContrastPalette.dangerRed)
                        .lineLimit(1)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(isWatchPairedWithPhone ? WatchHighContrastPalette.safeGreenSoft : WatchHighContrastPalette.dangerRedSoft)
                .clipShape(Capsule())
            }
            .padding(.horizontal, 8)
            
            if isWatchPairedWithPhone {
                HStack(spacing: 4) {
                    watchNavTabButton(
                        title: "SOS",
                        icon: "sos.circle.fill",
                        index: 0,
                        activeBg: WatchHighContrastPalette.dangerRed
                    )
                    watchNavTabButton(
                        title: "Vital",
                        icon: "heart.fill",
                        index: 1,
                        activeBg: WatchHighContrastPalette.brandOrange
                    )
                    watchNavTabButton(
                        title: "Jatuh",
                        icon: "figure.fall",
                        index: 2,
                        activeBg: isFallDetectedAlert ? WatchHighContrastPalette.dangerRed : WatchHighContrastPalette.brandOrange
                    )
                }
                .padding(.horizontal, 6)
            }
        }
    }
    
    private func watchNavTabButton(title: String, icon: String, index: Int, activeBg: Color) -> some View {
        let isSelected = (currentTab == index)
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) {
                currentTab = index
            }
        } label: {
            HStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 9, weight: .bold))
                Text(title)
                    .font(.system(size: 9, weight: .heavy, design: .rounded))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 5)
            .background(isSelected ? activeBg : WatchHighContrastPalette.brandOrangeSoft)
            .foregroundStyle(isSelected ? Color.white : WatchHighContrastPalette.inkPrimary)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(isSelected ? activeBg : WatchHighContrastPalette.cardBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
    
    private func triggerWatchVibrationAndNotification(title: String, body: String, dedupKey: String? = nil) {
        let key = dedupKey ?? title
        let now = Date()
        if let lastTime = lastWatchNotificationTimes[key], now.timeIntervalSince(lastTime) < 180 {
            activeBannerMessage = title
            return
        }
        lastWatchNotificationTimes[key] = now
        
        #if os(watchOS)
        WKInterfaceDevice.current().play(.notification)
        #endif
        activeBannerMessage = title
        
        let safeId = "WATCH-\(key.replacingOccurrences(of: " ", with: "-"))"
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [safeId])
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [safeId])
        
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let req = UNNotificationRequest(
            identifier: safeId,
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 0.4, repeats: false)
        )
        UNUserNotificationCenter.current().add(req)
    }
    
    private func triggerWatchNeedAssistance(viaGestureLabel: String? = nil) {
        guard !needAssistanceSent else {
            activeBannerMessage = "Butuh Bantuan Sudah Aktif"
            return
        }
        let nowTs = Date().timeIntervalSince1970
        WatchBackendSyncService.shared.writeSharedLocalPairingState(
            isPaired: true,
            code: nil,
            needAssistanceTimestamp: viaGestureLabel == nil ? nowTs : nil,
            handGestureRaw: viaGestureLabel != nil ? "double_clench_assist" : nil,
            handGestureTimestamp: viaGestureLabel != nil ? nowTs : nil
        )
        needAssistanceSent = true
        isWatchSOSRinging = true
        let desc = viaGestureLabel != nil
            ? "\(recipientName) memicu Butuh Bantuan via Sensor Gerakan Tangan (\(viaGestureLabel!))."
            : "\(recipientName) menekan tombol Butuh Bantuan pada Apple Watch."
        Task {
            _ = await WatchBackendSyncService.shared.sendEmergencyEvent(
                eventType: "manual_help",
                severity: "urgent",
                detectionMethod: viaGestureLabel != nil ? "device_event" : "manual",
                description: desc
            )
        }
        triggerWatchVibrationAndNotification(
            title: "Butuh Bantuan Terkirim (1x Notif)",
            body: desc,
            dedupKey: "watch-need-assist"
        )
    }
    
    private func triggerWatchSOS(viaGestureLabel: String? = nil) {
        guard !sosSent else {
            activeBannerMessage = "SOS Darurat Sudah Aktif"
            return
        }
        let nowTs = Date().timeIntervalSince1970
        WatchBackendSyncService.shared.writeSharedLocalPairingState(
            isPaired: true,
            code: nil,
            sosTimestamp: viaGestureLabel == nil ? nowTs : nil,
            handGestureRaw: viaGestureLabel != nil ? "wrist_shake_sos" : nil,
            handGestureTimestamp: viaGestureLabel != nil ? nowTs : nil
        )
        sosSent = true
        isWatchSOSRinging = true
        let desc = viaGestureLabel != nil
            ? "\(recipientName) memicu SOS Darurat via Sensor Gerakan Tangan (\(viaGestureLabel!))."
            : "\(recipientName) menekan Tombol SOS Darurat pada Apple Watch."
        Task {
            _ = await WatchBackendSyncService.shared.sendEmergencyEvent(
                eventType: "sos",
                severity: "emergency",
                detectionMethod: viaGestureLabel != nil ? "device_event" : "manual",
                description: desc
            )
        }
        triggerWatchVibrationAndNotification(
            title: "SOS Darurat Terkirim (1x Notif)",
            body: desc,
            dedupKey: "watch-sos"
        )
    }
    
    private func turnOffWatchSOSAndAssistance(reasonLabel: String = "Lansia Mematikan SOS") {
        let nowTs = Date().timeIntervalSince1970
        lastHandledClearEmergencyTs = nowTs
        sosSent = false
        needAssistanceSent = false
        isWatchSOSRinging = false
        isFallDetectedAlert = false
        fallAlertSentToFamily = false
        lastWatchNotificationTimes.removeValue(forKey: "watch-sos")
        lastWatchNotificationTimes.removeValue(forKey: "watch-need-assist")
        lastWatchNotificationTimes.removeValue(forKey: "watch-fall")
        WatchBackendSyncService.shared.writeSharedLocalPairingState(
            isPaired: true,
            code: nil,
            fallDetected: false,
            clearEmergencyTimestamp: nowTs
        )
        activeBannerMessage = "SOS & Bantuan Dimatikan (Aman)"
    }
    
    // MARK: - 1. Halaman Utama: Tombol SOS Lansia
    
    private var watchSOSMainPage: some View {
        ScrollView {
            VStack(spacing: 6) {
                if let banner = activeBannerMessage {
                    HStack(spacing: 5) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(WatchHighContrastPalette.safeGreen)
                        Text(banner)
                            .font(.system(size: 9, weight: .bold))
                            .lineLimit(2)
                        Spacer()
                        Button {
                            activeBannerMessage = nil
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(WatchHighContrastPalette.inkPrimary)
                    .foregroundStyle(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
                
                if showingSOSConfirm {
                    VStack(spacing: 6) {
                        Text("Kirim Darurat SOS ke Keluarga?")
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(WatchHighContrastPalette.inkPrimary)
                        
                        Button {
                            showingSOSConfirm = false
                            triggerWatchSOS()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "sos.circle.fill")
                                Text("YA, KIRIM SOS")
                            }
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(WatchHighContrastPalette.dangerRed)
                            .foregroundStyle(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        
                        Button {
                            showingSOSConfirm = false
                        } label: {
                            Text("Batal")
                                .font(.system(size: 10, weight: .bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background(Color.white)
                                .foregroundStyle(WatchHighContrastPalette.inkPrimary)
                                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .stroke(WatchHighContrastPalette.cardBorder, lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(8)
                    .background(WatchHighContrastPalette.dangerRedSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .stroke(WatchHighContrastPalette.dangerRed.opacity(0.4), lineWidth: 1.2)
                    )
                } else {
                    Button {
                        showingSOSConfirm = true
                    } label: {
                        VStack(spacing: 3) {
                            Image(systemName: "sos.circle.fill")
                                .font(.system(size: 28, weight: .black))
                                .foregroundStyle(Color.white)
                            Text("TOMBOL SOS")
                                .font(.system(size: 13, weight: .black, design: .rounded))
                                .foregroundStyle(Color.white)
                            Text("Panggil Bantuan Keluarga")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(Color.white.opacity(0.92))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            LinearGradient(
                                colors: [WatchHighContrastPalette.dangerRed, Color(red: 0.72, green: 0.05, blue: 0.10)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .shadow(color: WatchHighContrastPalette.dangerRed.opacity(0.25), radius: 4, y: 2)
                    }
                    .buttonStyle(.plain)
                }
                
                if sosSent || needAssistanceSent || isWatchSOSRinging {
                    VStack(spacing: 5) {
                        HStack(spacing: 4) {
                            Image(systemName: "phone.arrow.down.left.fill")
                                .foregroundStyle(WatchHighContrastPalette.dangerRed)
                                .font(.system(size: 10, weight: .bold))
                            Text(sosSent ? "Dering SOS Aktif" : "Butuh Bantuan Aktif")
                                .font(.system(size: 9, weight: .heavy))
                                .foregroundStyle(WatchHighContrastPalette.inkPrimary)
                        }
                        Button {
                            turnOffWatchSOSAndAssistance()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "phone.down.fill")
                                Text("Matikan SOS / Saya Aman")
                            }
                            .font(.system(size: 10, weight: .black, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(WatchHighContrastPalette.safeGreen)
                            .foregroundStyle(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(6)
                    .frame(maxWidth: .infinity)
                    .background(WatchHighContrastPalette.safeGreenSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                
                // Tombol Butuh Bantuan
                Button {
                    triggerWatchNeedAssistance()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "hand.raised.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text("BUTUH BANTUAN")
                            .font(.system(size: 10, weight: .black, design: .rounded))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(WatchHighContrastPalette.brandOrange)
                    .foregroundStyle(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                }
                .buttonStyle(.plain)
                
                // Sensor Gerakan Tangan Lansia (Spacious Vertical Rows)
                VStack(alignment: .leading, spacing: 5) {
                    Text("Sensor Gerakan Tangan:")
                        .font(.system(size: 9, weight: .heavy, design: .rounded))
                        .foregroundStyle(WatchHighContrastPalette.inkSecondary)
                    
                    VStack(spacing: 4) {
                        Button {
                            triggerWatchSOS(viaGestureLabel: "Goyang Pergelangan 3x")
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "hand.raised.brakesignal")
                                    .font(.system(size: 10, weight: .bold))
                                Text("Goyang 3x (Kirim SOS)")
                                    .font(.system(size: 9, weight: .heavy))
                                Spacer()
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .padding(.horizontal, 8)
                            .background(WatchHighContrastPalette.dangerRedSoft)
                            .foregroundStyle(WatchHighContrastPalette.dangerRed)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        
                        Button {
                            triggerWatchNeedAssistance(viaGestureLabel: "Kepal Tangan 2x")
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "hand.tap.fill")
                                    .font(.system(size: 10, weight: .bold))
                                Text("Kepal 2x (Butuh Bantuan)")
                                    .font(.system(size: 9, weight: .heavy))
                                Spacer()
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .padding(.horizontal, 8)
                            .background(Color.white)
                            .foregroundStyle(WatchHighContrastPalette.brandOrange)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        
                        Button {
                            turnOffWatchSOSAndAssistance(reasonLabel: "Gerakan Tangan Aman")
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "hand.thumbsup.fill")
                                    .font(.system(size: 10, weight: .bold))
                                Text("Usap Pelan (Matikan SOS)")
                                    .font(.system(size: 9, weight: .heavy))
                                Spacer()
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .padding(.horizontal, 8)
                            .background(WatchHighContrastPalette.safeGreenSoft)
                            .foregroundStyle(WatchHighContrastPalette.safeGreen)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(6)
                .background(WatchHighContrastPalette.brandOrangeSoft)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                
                // Kartu Ringkasan 2 Fitur Lainnya: Vital Kesehatan & Sensor Jatuh
                HStack(spacing: 5) {
                    Button {
                        currentTab = 1
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 3) {
                                Image(systemName: "heart.fill")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(WatchHighContrastPalette.dangerRed)
                                Text("\(heartRateBPM) BPM")
                                    .font(.system(size: 11, weight: .black, design: .rounded))
                                    .foregroundStyle(WatchHighContrastPalette.inkPrimary)
                                    .lineLimit(1)
                            }
                            Text("SpO2 \(spO2Percent)% • Aktif")
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(WatchHighContrastPalette.safeGreen)
                        }
                        .padding(7)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(WatchHighContrastPalette.brandOrangeSoft)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(WatchHighContrastPalette.cardBorder, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    
                    Button {
                        currentTab = 2
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 3) {
                                Image(systemName: "figure.fall")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(isFallDetectedAlert ? WatchHighContrastPalette.dangerRed : WatchHighContrastPalette.safeGreen)
                                Text(isFallDetectedAlert ? "Jatuh!" : "Aman")
                                    .font(.system(size: 11, weight: .black, design: .rounded))
                                    .foregroundStyle(isFallDetectedAlert ? WatchHighContrastPalette.dangerRed : WatchHighContrastPalette.inkPrimary)
                                    .lineLimit(1)
                            }
                            Text("Sensor Jatuh")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(WatchHighContrastPalette.inkSecondary)
                        }
                        .padding(7)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(WatchHighContrastPalette.brandOrangeSoft)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(WatchHighContrastPalette.cardBorder, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 6)
        }
    }
    
    // MARK: - 2. Halaman Deteksi Kesehatan
    
    private var watchHealthDetectionPage: some View {
        ScrollView {
            VStack(spacing: 6) {
                HStack(spacing: 4) {
                    Circle()
                        .fill(WatchHighContrastPalette.safeGreen)
                        .frame(width: 6, height: 6)
                    Text("Sinkron Otomatis ke HP Keluarga")
                        .font(.system(size: 8.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(WatchHighContrastPalette.inkPrimary)
                        .lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 3.5)
                .background(WatchHighContrastPalette.safeGreenSoft)
                .clipShape(Capsule())
                
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 5), GridItem(.flexible(), spacing: 5)], spacing: 5) {
                    watchMetricTile(
                        title: "Jantung",
                        value: "\(heartRateBPM)",
                        unit: "BPM",
                        icon: "heart.fill",
                        iconColor: WatchHighContrastPalette.dangerRed,
                        isAlert: isHealthAnomalyDetected
                    )
                    watchMetricTile(
                        title: "Oksigen",
                        value: "\(spO2Percent)%",
                        unit: "SpO2",
                        icon: "lungs.fill",
                        iconColor: WatchHighContrastPalette.brandOrange,
                        isAlert: isHealthAnomalyDetected
                    )
                    watchMetricTile(
                        title: "Stres HRV",
                        value: "\(stressScore)",
                        unit: stressLabel,
                        icon: "brain.head.profile.fill",
                        iconColor: WatchHighContrastPalette.brandOrange,
                        isAlert: stressScore > 70
                    )
                    watchMetricTile(
                        title: "Tidur",
                        value: String(format: "%.1f", sleepHours),
                        unit: "Jam/Mlm",
                        icon: "bed.double.fill",
                        iconColor: WatchHighContrastPalette.safeGreen,
                        isAlert: false
                    )
                }
                
                if isHealthAnomalyDetected {
                    VStack(spacing: 5) {
                        Text("Apakah Anda baik-baik saja?")
                            .font(.system(size: 10, weight: .heavy))
                            .foregroundStyle(WatchHighContrastPalette.inkPrimary)
                        
                        Button {
                            applyWatchSimulationScenario(.normalLive)
                        } label: {
                            Text("Saya Baik-Baik Saja")
                                .font(.system(size: 10, weight: .black))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(WatchHighContrastPalette.safeGreen)
                                .foregroundStyle(Color.white)
                                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        
                        Button {
                            guard !sosSent else {
                                currentTab = 0
                                return
                            }
                            let nowTs = Date().timeIntervalSince1970
                            sosSent = true
                            isWatchSOSRinging = true
                            WatchBackendSyncService.shared.writeSharedLocalPairingState(
                                isPaired: true,
                                code: nil,
                                sosTimestamp: nowTs
                            )
                            Task {
                                _ = await WatchBackendSyncService.shared.sendEmergencyEvent(
                                    eventType: "sos",
                                    severity: "emergency",
                                    detectionMethod: "personalized_anomaly",
                                    description: "Anomali detak jantung (\(heartRateBPM) BPM), SpO2 (\(spO2Percent)%), Stres (\(stressScore)) membutuhkan bantuan SOS."
                                )
                                triggerWatchVibrationAndNotification(
                                    title: "SOS Kesehatan Terkirim",
                                    body: "Peringatan SOS & anomali kesehatan dikirim ke HP keluarga.",
                                    dedupKey: "watch-sos"
                                )
                            }
                            currentTab = 0
                        } label: {
                            Text("Panggil Bantuan SOS")
                                .font(.system(size: 10, weight: .black))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(WatchHighContrastPalette.dangerRed)
                                .foregroundStyle(Color.white)
                                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(7)
                    .background(WatchHighContrastPalette.dangerRedSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                }
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 6)
        }
    }
    
    private func watchMetricTile(
        title: String,
        value: String,
        unit: String,
        icon: String,
        iconColor: Color,
        isAlert: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(isAlert ? WatchHighContrastPalette.dangerRed : iconColor)
                Text(title)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(WatchHighContrastPalette.inkSecondary)
                    .lineLimit(1)
            }
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.system(size: 15, weight: .black, design: .rounded))
                    .foregroundStyle(isAlert ? WatchHighContrastPalette.dangerRed : WatchHighContrastPalette.inkPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(unit)
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(WatchHighContrastPalette.inkSecondary)
                    .lineLimit(1)
            }
        }
        .padding(7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isAlert ? WatchHighContrastPalette.dangerRedSoft : WatchHighContrastPalette.brandOrangeSoft)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(isAlert ? WatchHighContrastPalette.dangerRed : WatchHighContrastPalette.cardBorder, lineWidth: 1)
        )
    }
    
    // MARK: - 3. Halaman Deteksi Jatuh Otomatis
    
    private var watchFallDetectionPage: some View {
        ScrollView {
            VStack(spacing: 6) {
                if isFallDetectedAlert {
                    VStack(spacing: 6) {
                        HStack(spacing: 6) {
                            Image(systemName: "figure.fall.circle.fill")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(WatchHighContrastPalette.dangerRed)
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Terdeteksi Jatuh!")
                                    .font(.system(size: 11, weight: .black))
                                    .foregroundStyle(WatchHighContrastPalette.dangerRed)
                                Text("Kirim sinyal darurat?")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(WatchHighContrastPalette.inkPrimary)
                            }
                            Spacer()
                        }
                        
                        Button {
                            let nowTs = Date().timeIntervalSince1970
                            WatchBackendSyncService.shared.writeSharedLocalPairingState(
                                isPaired: true,
                                code: nil,
                                fallDetected: true,
                                fallTimestamp: nowTs
                            )
                            fallAlertSentToFamily = true
                            sosSent = true
                            Task {
                                _ = await WatchBackendSyncService.shared.syncWatchHealthMetrics(
                                    heartRate: heartRateBPM,
                                    spO2: spO2Percent,
                                    stressScore: 82,
                                    sleepHours: sleepHours,
                                    fallDetected: true
                                )
                                _ = await WatchBackendSyncService.shared.sendEmergencyEvent(
                                    eventType: "fall_suspected",
                                    severity: "emergency",
                                    detectionMethod: "device_event",
                                    description: "Sensor Apple Watch mendeteksi insiden jatuh pada \(recipientName)."
                                )
                                triggerWatchVibrationAndNotification(
                                    title: "Darurat Jatuh Terkirim!",
                                    body: "Notifikasi Deteksi Jatuh & titik GPS telah diterima HP keluarga.",
                                    dedupKey: "watch-fall"
                                )
                            }
                        } label: {
                            Text("KIRIM DARURAT JATUH")
                                .font(.system(size: 10, weight: .black, design: .rounded))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(WatchHighContrastPalette.dangerRed)
                                .foregroundStyle(Color.white)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        
                        Button {
                            isFallDetectedAlert = false
                            fallAlertSentToFamily = false
                            WatchBackendSyncService.shared.writeSharedLocalPairingState(
                                isPaired: true,
                                code: nil,
                                fallDetected: false
                            )
                            triggerWatchVibrationAndNotification(
                                title: "Peringatan Jatuh Dibatalkan",
                                body: "\(recipientName) mengonfirmasi kondisi aman.",
                                dedupKey: "watch-fall-cancel"
                            )
                        } label: {
                            Text("Saya Aman (Batal)")
                                .font(.system(size: 10, weight: .heavy))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(Color.white)
                                .foregroundStyle(WatchHighContrastPalette.inkPrimary)
                                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .stroke(WatchHighContrastPalette.cardBorder, lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(8)
                    .background(WatchHighContrastPalette.dangerRedSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(WatchHighContrastPalette.dangerRed, lineWidth: 1.2)
                    )
                } else {
                    VStack(spacing: 6) {
                        HStack(spacing: 7) {
                            ZStack {
                                Circle()
                                    .fill(WatchHighContrastPalette.safeGreenSoft)
                                    .frame(width: 28, height: 28)
                                Image(systemName: "checkmark.shield.fill")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(WatchHighContrastPalette.safeGreen)
                            }
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Sensor Jatuh Aktif")
                                    .font(.system(size: 11, weight: .black, design: .rounded))
                                    .foregroundStyle(WatchHighContrastPalette.inkPrimary)
                                Text("Pantau Otomatis 24 Jam")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(WatchHighContrastPalette.inkSecondary)
                            }
                            Spacer()
                        }
                        .padding(8)
                        .background(WatchHighContrastPalette.brandOrangeSoft)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .stroke(WatchHighContrastPalette.cardBorder, lineWidth: 1)
                        )
                        
                        Button {
                            isFallDetectedAlert = true
                            let nowTs = Date().timeIntervalSince1970
                            WatchBackendSyncService.shared.writeSharedLocalPairingState(
                                isPaired: true,
                                code: nil,
                                fallDetected: true,
                                fallTimestamp: nowTs
                            )
                            fallAlertSentToFamily = true
                            sosSent = true
                            Task {
                                _ = await WatchBackendSyncService.shared.syncWatchHealthMetrics(
                                    heartRate: heartRateBPM,
                                    spO2: spO2Percent,
                                    stressScore: 82,
                                    sleepHours: sleepHours,
                                    fallDetected: true
                                )
                                _ = await WatchBackendSyncService.shared.sendEmergencyEvent(
                                    eventType: "fall_suspected",
                                    severity: "emergency",
                                    detectionMethod: "device_event",
                                    description: "Sensor Apple Watch mendeteksi insiden jatuh pada \(recipientName)."
                                )
                            }
                            triggerWatchVibrationAndNotification(
                                title: "Deteksi Jatuh Terkirim ke HP!",
                                body: "Sinyal Deteksi Jatuh langsung dikirim ke HP keluarga.",
                                dedupKey: "watch-fall"
                            )
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "figure.fall")
                                Text("Laporkan Insiden Jatuh")
                            }
                            .font(.system(size: 10, weight: .black, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(WatchHighContrastPalette.dangerRed)
                            .foregroundStyle(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                
                if fallAlertSentToFamily {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(WatchHighContrastPalette.safeGreen)
                            .font(.system(size: 10, weight: .bold))
                        Text("Laporan Jatuh Terkirim")
                            .font(.system(size: 9, weight: .heavy))
                            .foregroundStyle(WatchHighContrastPalette.inkPrimary)
                    }
                    .padding(.vertical, 5)
                    .padding(.horizontal, 8)
                    .frame(maxWidth: .infinity)
                    .background(WatchHighContrastPalette.safeGreenSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 6)
        }
    }
}

#Preview("ELORA Watch") {
    ContentView()
}
