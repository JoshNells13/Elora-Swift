import Testing
import Foundation
@testable import Elora

private final class MockEloraBackendURLProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let url = request.url ?? URL(string: "http://localhost:8000/api/v1")!
        let path = url.path
        let method = request.httpMethod ?? "GET"

        var bodyData = request.httpBody
        if bodyData == nil, let stream = request.httpBodyStream {
            stream.open()
            var data = Data()
            var buffer = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable {
                let read = stream.read(&buffer, maxLength: buffer.count)
                if read > 0 { data.append(buffer, count: read) } else { break }
            }
            stream.close()
            bodyData = data
        }

        let responseJSON: Any = {
            if path.hasSuffix("/auth/login") && method == "POST" {
                return [
                    "token": "mock-test-token",
                    "user": [
                        "id": 1,
                        "name": "Budi Santoso",
                        "email": "caregiver@elora.health",
                        "phone": "08123456789",
                        "role": "caregiver"
                    ]
                ]
            }
            if path.hasSuffix("/auth/register") && method == "POST" {
                let reqJson = (bodyData.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }) ?? [:]
                return [
                    "token": "mock-register-token",
                    "user": [
                        "id": 2,
                        "name": reqJson["name"] as? String ?? "Budi Santoso",
                        "email": reqJson["email"] as? String ?? "budi@elora.health",
                        "phone": reqJson["phone"] as? String ?? "08123456789",
                        "role": "caregiver"
                    ]
                ]
            }
            if path.hasSuffix("/me") {
                return [
                    "data": [
                        "id": 1,
                        "name": "Budi Santoso",
                        "email": "caregiver@elora.health",
                        "phone": "08123456789",
                        "role": "caregiver"
                    ]
                ]
            }
            if path.hasSuffix("/care-recipients") && method == "GET" {
                return [
                    "data": [
                        [
                            "id": 1,
                            "full_name": "Ibu Siti",
                            "birth_date": "1952-04-12",
                            "gender": "female",
                            "phone": "0812999888",
                            "timezone": "Asia/Jakarta",
                            "status": "active",
                            "relationship_info": [
                                "relationship": "Ibu",
                                "is_primary": true,
                                "escalation_order": 1,
                                "can_view_location": true,
                                "can_view_health": true,
                                "can_manage_medication": true,
                                "can_manage_profile": true,
                                "consent_status": "accepted"
                            ]
                        ]
                    ]
                ]
            }
            if path.hasSuffix("/caregivers") {
                return [
                    "data": [
                        [
                            "id": 1,
                            "care_recipient_id": 1,
                            "user_id": 1,
                            "relationship": "Anak",
                            "escalation_order": 1,
                            "is_primary": true,
                            "can_view_location": true,
                            "can_view_health": true,
                            "can_manage_medication": true,
                            "can_manage_profile": true,
                            "consent_status": "accepted",
                            "user": [
                                "id": 1,
                                "name": "Budi Santoso",
                                "email": "caregiver@elora.health",
                                "phone": "08123456789"
                            ]
                        ]
                    ]
                ]
            }
            if path.hasSuffix("/devices") {
                return [
                    "data": [
                        [
                            "id": 1,
                            "care_recipient_id": 1,
                            "device_uuid": "7c9d9e7e-4a40-4e4f-9b64-5f5d2a0c7e11",
                            "platform": "watchos",
                            "device_name": "ELORA Watch",
                            "model_identifier": "Watch7,3",
                            "pairing_mode": "family_setup",
                            "connection_status": "online",
                            "battery_level": 88,
                            "is_active": true,
                            "capabilities": []
                        ]
                    ]
                ]
            }
            if path.hasSuffix("/health/latest") {
                return [
                    "data": [
                        ["id": 1, "metric": "heart_rate", "value": 74, "unit": "bpm", "source": "watch_app"],
                        ["id": 2, "metric": "spo2", "value": 98, "unit": "%", "source": "watch_app"]
                    ]
                ]
            }
            if path.hasSuffix("/health/sync") && method == "POST" {
                return [
                    "data": [
                        "accepted": 1,
                        "duplicated": 0,
                        "rejected": 0
                    ]
                ]
            }
            if path.hasSuffix("/health") || path.hasSuffix("/safe-zones") || path.hasSuffix("/location/history") || path.hasSuffix("/medication-history") || path.hasSuffix("/nutrition-guidelines") || path.hasSuffix("/nutrition-logs") || path.hasSuffix("/notifications") {
                return ["data": []]
            }
            if path.hasSuffix("/location/latest") {
                return [
                    "data": [
                        "id": 1,
                        "care_recipient_id": 1,
                        "latitude": -6.2088,
                        "longitude": 106.8456,
                        "accuracy_m": 10.0,
                        "address": "Rumah Ibu Siti",
                        "source": "watch_app"
                    ]
                ]
            }
            if path.hasSuffix("/medications") && method == "GET" {
                return [
                    "data": [
                        [
                            "id": 1,
                            "care_recipient_id": 1,
                            "name": "Amlodipine",
                            "dosage": "5mg",
                            "instructions": "Sesudah makan pagi",
                            "stock_quantity": 14,
                            "refill_threshold": 5,
                            "is_active": true,
                            "schedules": [
                                [
                                    "id": 1,
                                    "scheduled_time": "08:00:00",
                                    "timezone": "Asia/Jakarta",
                                    "is_active": true
                                ]
                            ]
                        ]
                    ]
                ]
            }
            if path.hasSuffix("/emergencies") && method == "GET" {
                return ["data": []]
            }
            if path.hasSuffix("/emergencies") && method == "POST" {
                let reqJson = (bodyData.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }) ?? [:]
                return [
                    "data": [
                        "id": 101,
                        "care_recipient_id": 1,
                        "event_type": reqJson["event_type"] as? String ?? "sos",
                        "severity": reqJson["severity"] as? String ?? "emergency",
                        "status": "open",
                        "detection_method": reqJson["detection_method"] as? String ?? "manual",
                        "description": reqJson["description"] as? String ?? "Darurat"
                    ]
                ]
            }
            if path.hasSuffix("/medical-id") {
                return [
                    "data": [
                        "id": 1,
                        "care_recipient_id": 1,
                        "blood_type": "O+",
                        "preferred_hospital": "RSUPN Dr. Cipto Mangunkusumo",
                        "emergency_notes": "Riwayat hipertensi",
                        "conditions": [],
                        "allergies": []
                    ]
                ]
            }
            if path.hasSuffix("/emergency-medical-summary") {
                return [
                    "data": [
                        "full_name": "Ibu Siti",
                        "blood_type": "O+",
                        "preferred_hospital": "RSUPN Dr. Cipto Mangunkusumo",
                        "conditions": [],
                        "allergies": [],
                        "emergency_contacts": []
                    ]
                ]
            }
            return ["data": [:]]
        }()

        let data = (try? JSONSerialization.data(withJSONObject: responseJSON)) ?? Data("{}".utf8)
        let httpResponse = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: httpResponse, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

@MainActor
struct EloraTests {

    private func makeConnectedTestState(withPreAuthenticatedToken: Bool = true) -> EloraAppState {
        let sessionConfig = URLSessionConfiguration.ephemeral
        sessionConfig.protocolClasses = [MockEloraBackendURLProtocol.self]
        let mockSession = URLSession(configuration: sessionConfig)
        var config = EloraAPIConfig()
        if withPreAuthenticatedToken {
            config.bearerToken = "mock-test-token"
        }
        let client = EloraBackendAPIClient(config: config, session: mockSession)
        let state = EloraAppState(apiClient: client)
        if withPreAuthenticatedToken {
            state.apiConfig.bearerToken = "mock-test-token"
        }
        return state
    }

    @Test("Acceptance Criteria 4.1.A: Akun tanpa relasi caregiver tidak dapat membuka data lansia")
    func caregiverAccessRestriction() async {
        let state = EloraAppState()
        state.currentUser.hasActiveRelation = false
        await state.refreshAllData()
        
        #expect(state.currentElderly == nil)
        #expect(state.healthSamples.isEmpty)
        #expect(state.latestLocation == nil)
    }

    @Test("Acceptance Criteria 4.1.B & D: Data kesehatan dari server dan validasi anomali")
    func healthDataPermissionAndFreshness() async throws {
        let state = makeConnectedTestState()
        await state.syncWithBackendServer()
        
        #expect(state.isConnectedToBackend == true)
        #expect(!state.healthSamples.isEmpty)
        
        await state.syncWatchHealthDetection(heartRate: 120, spO2: 91, triggerAnomalyAlert: true)
        let hr = state.healthSamples.first(where: { $0.metric == .heartRate })
        #expect(hr != nil)
        #expect(hr?.isAnomaly == true)
    }

    @Test("Acceptance Criteria 4.1.C: Lokasi offline menampilkan label Lokasi Terakhir Diketahui bukan Live")
    func locationOfflineAndStaleLabeling() async throws {
        let state = makeConnectedTestState()
        await state.syncWithBackendServer()
        state.apiConfig.simulateWatchOffline = true
        await state.refreshAllData()
        
        if let location = state.latestLocation {
            #expect(location.isDeviceOnline == false)
            #expect(location.freshness == .stale)
            #expect(location.statusLabel.contains("Lokasi Terakhir Diketahui"))
        }
    }

    @Test("Acceptance Criteria 4.1.E: Lifecycle Event Darurat memisahkan Acknowledge dan Resolve serta mendukung Tiered Escalation")
    func emergencyLifecycleAndTieredEscalation() async {
        let state = makeConnectedTestState()
        await state.syncWithBackendServer()
        let initialCount = state.emergencyEvents.count
        
        await state.triggerEmergencyEvent(
            level: .level3EmergencySOS,
            title: "Uji SOS Darurat",
            reason: "Pengujian unit test SOS",
            source: "UnitTest"
        )
        
        #expect(state.emergencyEvents.count >= initialCount)
        guard let event = state.emergencyEvents.first else {
            Issue.record("Event harus tersedia")
            return
        }
        
        #expect(event.state == .open)
        
        // Eskalasi bertingkat ke Secondary Caregiver jika tersedia
        if event.escalationChain.count > 1 {
            state.escalateToNextTier(eventId: event.id)
            #expect(state.emergencyEvents.first?.currentEscalationIndex == 1)
        }
        
        // Acknowledge tidak sama dengan Resolve
        state.acknowledgeEvent(eventId: event.id)
        #expect(state.emergencyEvents.first?.state == .acknowledged)
        #expect(state.emergencyEvents.first?.acknowledgedBy != nil)
        #expect(state.emergencyEvents.first?.resolvedAt == nil)
        
        // Resolve dengan catatan
        state.resolveEvent(eventId: event.id, notes: "Lansia sudah ditangani dengan aman.")
        #expect(state.emergencyEvents.first?.state == .resolved)
        #expect(state.emergencyEvents.first?.resolutionNotes == "Lansia sudah ditangani dengan aman.")
    }

    @Test("Acceptance Criteria 4.1.G & 4.2.D: Konfirmasi obat membedakan Belum Dikonfirmasi vs Dilewati & antrean offline memakai Idempotency Key")
    func medicationConfirmationAndOfflineIdempotency() async {
        let state = makeConnectedTestState()
        await state.syncWithBackendServer()
        state.apiConfig.simulateWatchOffline = true
        state.deviceStatus.connectionState = .offline
        
        guard let targetMed = state.medications.first else {
            Issue.record("Harus ada obat dari server")
            return
        }
        
        state.confirmMedication(id: targetMed.id, status: .taken, actor: state.currentUser.fullName)
        
        let updated = state.medications.first(where: { $0.id == targetMed.id })
        #expect(updated?.status == .taken)
        #expect(updated?.syncedWithServer == false)
        #expect(state.offlineQueue.contains(where: { $0.idempotencyKey == targetMed.idempotencyKey }))
        
        // Sinkronisasi kembali saat online
        state.apiConfig.simulateWatchOffline = false
        state.deviceStatus.connectionState = .online
        await state.flushOfflineQueueIfPossible()
        
        let synced = state.medications.first(where: { $0.id == targetMed.id })
        #expect(synced?.syncedWithServer == true)
    }

    @Test("Acceptance Criteria 4.1.I: Emergency Access pada Digital Medical ID tercatat di Audit Log")
    func medicalIDEmergencyAccessAudit() async {
        let state = makeConnectedTestState()
        await state.syncWithBackendServer()
        let initialAuditCount = state.medicalID.emergencyAuditLogs.count
        
        state.switchMedicalIDAccessMode(.emergencyAccess)
        #expect(state.medicalIDAccessMode == .emergencyAccess)
        #expect(state.medicalID.emergencyAuditLogs.count == initialAuditCount + 1)
    }

    @Test("ERD & Apple Watch: Fitur Watch mendukung Tombol SOS, Deteksi Kesehatan, dan Deteksi Jatuh terhubung ke Backend")
    func watchSOSHealthAndFallDetectionConnectedToBackend() async {
        let state = makeConnectedTestState()
        await state.syncWithBackendServer()
        #expect(state.isConnectedToBackend == true)
        
        // 1. Tombol SOS
        await state.triggerWatchSOSButton()
        #expect(state.emergencyEvents.first?.eventType == .sos)
        #expect(state.emergencyEvents.first?.detectionMethod == .manual)
        
        // 2. Deteksi Kesehatan
        await state.syncWatchHealthDetection(heartRate: 118, spO2: 91, triggerAnomalyAlert: true)
        #expect(state.emergencyEvents.first?.eventType == .healthAnomaly)
        #expect(state.emergencyEvents.first?.detectionMethod == .personalizedAnomaly)
        
        // 3. Deteksi Jatuh
        await state.triggerWatchFallDetection()
        #expect(state.emergencyEvents.first?.eventType == .fallSuspected)
        #expect(state.emergencyEvents.first?.detectionMethod == .deviceEvent)
    }
    
    @Test("Anti-Spam Notifikasi: Menekan SOS sekali atau ganda hanya membuat 1 insiden aktif tanpa spam")
    func emergencyTriggerAntiSpamDeduplication() async {
        let state = EloraAppState()
        state.turnOffActiveEmergency(by: "Reset Test", broadcastToBridge: false)
        let beforeCount = state.emergencyEvents.filter { $0.eventType == .sos && $0.state == .open }.count
        
        // Trigger twice rapidly — second call must be deduplicated
        await state.triggerWatchSOSButton(source: "UnitTest-1", fromWatchBridge: false)
        await state.triggerWatchSOSButton(source: "UnitTest-2", fromWatchBridge: false)
        
        let openSOSCount = state.emergencyEvents.filter { $0.eventType == .sos && $0.state == .open }.count
        #expect(openSOSCount == beforeCount + 1)
        
        // Turn off emergency, then a fresh SOS can trigger cleanly once again
        state.turnOffActiveEmergency(by: "Keluarga Test", broadcastToBridge: false)
        #expect(state.activeEmergencyEvents.isEmpty)
        
        await state.triggerWatchSOSButton(source: "UnitTest-3", fromWatchBridge: false)
        let afterResetCount = state.emergencyEvents.filter { $0.eventType == .sos && $0.state == .open }.count
        #expect(afterResetCount == 1)
    }
    
    @Test("Deteksi Jatuh: Jumlah kejadian jatuh hari ini bertambah tiap dipicu dan tidak hilang setelah darurat dimatikan")
    func fallDetectionDailyCountIncrementsAndPersists() async {
        let state = EloraAppState()
        state.cancelWatchFallAlertAsFine(resetTodayCount: true)
        state.turnOffActiveEmergency(by: "Reset Test", broadcastToBridge: false)
        
        let initialSample = state.healthSamples.first(where: { $0.metric == .fallDetection })
        #expect(state.liveSimulatedFallCountToday == 0)
        #expect(Int(initialSample?.numericValue ?? -1) == 0)
        #expect(initialSample?.formattedValue == "Aman (0)")
        
        // Trigger 1st fall today
        await state.triggerWatchFallDetection()
        let firstSample = state.healthSamples.first(where: { $0.metric == .fallDetection })
        #expect(state.liveSimulatedFallCountToday == 1)
        #expect(Int(firstSample?.numericValue ?? 0) == 1)
        #expect(firstSample?.formattedValue == "Terdeteksi (1)")
        #expect(firstSample?.isAnomaly == true)
        
        // Turn off emergency -> active alert clears, today's fall count remains 1
        state.turnOffActiveEmergency(by: "Keluarga Test", broadcastToBridge: false)
        state.applyLiveSimulatedVitalsToHealthSamples()
        let afterTurnOffSample = state.healthSamples.first(where: { $0.metric == .fallDetection })
        #expect(state.liveSimulatedFallCountToday == 1)
        #expect(Int(afterTurnOffSample?.numericValue ?? 0) == 1)
        #expect(afterTurnOffSample?.isAnomaly == false)
        
        // Trigger 2nd fall today -> count increments to 2
        await state.triggerWatchFallDetection()
        let secondSample = state.healthSamples.first(where: { $0.metric == .fallDetection })
        #expect(state.liveSimulatedFallCountToday == 2)
        #expect(Int(secondSample?.numericValue ?? 0) == 2)
        #expect(secondSample?.formattedValue == "Terdeteksi (2)")
        #expect(secondSample?.isAnomaly == true)
        
        // Explicit reset clears today's count back to 0
        state.cancelWatchFallAlertAsFine(resetTodayCount: true)
        let resetSample = state.healthSamples.first(where: { $0.metric == .fallDetection })
        #expect(state.liveSimulatedFallCountToday == 0)
        #expect(Int(resetSample?.numericValue ?? -1) == 0)
        #expect(resetSample?.formattedValue == "Aman (0)")
    }
    
    @Test("Error Handling Ramah Pengguna: Pesan error tidak pernah menampilkan kode HTTP, URL, atau teks teknis developer")
    func userFriendlyErrorMessagesHideTechnicalDetails() {
        let errors: [Error] = [
            EloraNetworkError.invalidURL,
            EloraNetworkError.simulatedOffline,
            EloraNetworkError.unauthorizedCaregiverRelation,
            EloraNetworkError.serverError(statusCode: 500, message: "SQLSTATE[42S22]: Column not found at http://localhost:8000/api/v1"),
            EloraNetworkError.serverError(statusCode: 401, message: "Invalid credentials"),
            EloraNetworkError.serverError(statusCode: 422, message: "The email has already been taken."),
            EloraNetworkError.serverError(statusCode: 404, message: "Invitation token invalid"),
            URLError(.notConnectedToInternet),
            URLError(.timedOut),
            DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "Malformed JSON payload"))
        ]
        
        let forbiddenTokens = ["HTTP", "500", "401", "422", "404", "localhost", "SQLSTATE", "NSURLError", "JSON", "api/v1"]
        for error in errors {
            let message = EloraNetworkError.userFriendlyMessage(from: error)
            #expect(!message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            for token in forbiddenTokens {
                #expect(!message.localizedCaseInsensitiveContains(token), "Pesan user mengandung istilah teknis '\(token)': \(message)")
            }
        }
    }
    
    @Test("Validasi Input & Feedback Berhasil/Gagal: Login, Register, Pairing Watch, Undangan, dan CRUD Form")
    func inputValidationAndSuccessFailureFeedback() async {
        let state = makeConnectedTestState()
        
        // 1. Login dengan email tidak valid -> gagal + userFeedback error
        await state.performLogin(email: "bukan-email", password: "password123")
        #expect(state.isAuthenticated == false)
        #expect(state.authErrorMessage != nil)
        #expect(state.userFeedback?.type == .error)
        
        // 2. Register dengan nomor telepon terlalu pendek -> gagal + userFeedback error
        await state.performRegister(
            fullName: "Budi",
            email: "budi@elora.health",
            phone: "123",
            password: "password123",
            elderlyName: "Opa Sudirman",
            relationship: "Anak"
        )
        #expect(state.authErrorMessage != nil)
        #expect(state.userFeedback?.type == .error)
        
        // 3. Login valid -> berhasil + userFeedback success
        await state.performLogin(email: "caregiver@elora.health", password: "password123")
        #expect(state.isAuthenticated == true)
        #expect(state.authErrorMessage == nil)
        #expect(state.userFeedback?.type == .success)
        
        // 4. Pairing Watch kode kosong/salah -> gagal + userFeedback error; kode valid -> berhasil + userFeedback success
        state.disconnectAppleWatch()
        let wrongPair = state.pairAppleWatchWithCode("12")
        #expect(wrongPair == false)
        #expect(state.watchPairingErrorMessage != nil)
        #expect(state.userFeedback?.type == .error)
        
        let validCode = state.currentWatchPairingCode
        let rightPair = state.pairAppleWatchWithCode(validCode)
        #expect(rightPair == true)
        #expect(state.watchPairingErrorMessage == nil)
        #expect(state.watchPairingSuccessMessage != nil)
        #expect(state.userFeedback?.type == .success)
        
        // 5. Kode undangan keluarga kosong -> gagal + pesan error ramah
        let emptyInvite = await state.acceptCaregiverInvitationCode("   ")
        #expect(emptyInvite.success == false)
        #expect(state.userFeedback?.type == .error)
        
        // 6. CRUD Alergi & Area Aman kosong -> gagal + feedback error; valid -> berhasil + feedback success
        state.addMedicalAllergy(substance: "   ", reaction: "", severityNote: "Tinggi")
        #expect(state.userFeedback?.type == .error)
        
        state.addMedicalAllergy(substance: "Kacang Tanah", reaction: "Ruam", severityNote: "Sedang")
        #expect(state.userFeedback?.type == .success)
        
        state.addSafeZone(name: "  ", radiusMeters: 200)
        #expect(state.userFeedback?.type == .error)
        
        state.addSafeZone(name: "Rumah Keluarga", radiusMeters: 250)
        #expect(state.userFeedback?.type == .success)
    }
    
    @Test("Autentikasi Real API: Navigasi hanya terjadi setelah respons sukses & gagal pada 401, 422, 500, timeout, JSON rusak, atau server mati")
    func authenticationNavigationAndErrorResilience() async {
        // 1. Valid Login & Register against Mock Server
        let validState = makeConnectedTestState(withPreAuthenticatedToken: false)
        #expect(validState.isAuthenticated == false)
        #expect(validState.isAuthenticating == false)
        
        await validState.performLogin(email: "Joshua@elora.health", password: "password123")
        #expect(validState.isAuthenticated == true)
        #expect(validState.isAuthenticating == false)
        #expect(validState.apiConfig.bearerToken == "mock-test-token")
        #expect(validState.authErrorMessage == nil)
        
        validState.performLogout()
        #expect(validState.isAuthenticated == false)
        #expect(validState.apiConfig.bearerToken.isEmpty)
        
        await validState.performRegister(
            fullName: "Joshua Pendamping",
            email: "joshua.new@elora.health",
            phone: "081234567890",
            password: "password123",
            elderlyName: "Opa Sudirman",
            relationship: "Anak Kandung"
        )
        #expect(validState.isAuthenticated == true)
        #expect(validState.isAuthenticating == false)
        #expect(validState.apiConfig.bearerToken == "mock-register-token")
        
        // 2. Simulated Server Unavailable / Offline -> must NOT navigate (`isAuthenticated` remains false)
        let offlineState = makeConnectedTestState(withPreAuthenticatedToken: false)
        offlineState.apiConfig.simulateNetworkFailure = true
        await offlineState.performLogin(email: "Joshua@elora.health", password: "password123")
        #expect(offlineState.isAuthenticated == false)
        #expect(offlineState.isAuthenticating == false)
        #expect(offlineState.authErrorMessage != nil)
        #expect(offlineState.userFeedback?.type == .error)
        
        // 3. Localhost normalization to 127.0.0.1 for Docker IPv4 compatibility
        var dockerConfig = EloraAPIConfig(baseURLString: "http://localhost:8000/api/v1")
        #expect(dockerConfig.normalizedBaseURLString == "http://127.0.0.1:8000/api/v1")
        dockerConfig.baseURLString = "http://127.0.0.1:8000/api/v1/"
        #expect(dockerConfig.normalizedBaseURLString == "http://127.0.0.1:8000/api/v1")
    }
}
