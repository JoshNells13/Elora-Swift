import SwiftUI
import MapKit

struct ContentView: View {
    @State private var appState = EloraAppState()
    @State private var selectedTab: Int = 0
    
    var body: some View {
        #if os(watchOS)
        if appState.isSplashScreenActive {
            EloraSplashScreenView()
        } else {
            EloraWatchSimulatorView(appState: appState)
        }
        #else
        Group {
            if appState.isSplashScreenActive {
                EloraSplashScreenView()
            } else if !appState.isAuthenticated {
                EloraAuthenticationView(appState: appState)
            } else {
                VStack(spacing: 0) {
                    EloraSOSRingingCallBannerView(appState: appState)
                    
                    if let feedback = appState.userFeedback {
                        EloraUserFeedbackBannerView(feedback: feedback) {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                appState.userFeedback = nil
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 4)
                    }
                    
                    TabView(selection: $selectedTab) {
                        FamilyDashboardView(appState: appState, selectedTab: $selectedTab)
                            .tabItem {
                                Label("Beranda", systemImage: "house.fill")
                            }
                            .tag(0)
                        
                        LocationAndSafeJourneyView(appState: appState)
                            .tabItem {
                                Label("Lokasi", systemImage: "location.fill")
                            }
                            .tag(1)
                        
                        EmergencyResponseView(appState: appState)
                            .tabItem {
                                Label("Darurat", systemImage: "sos.circle.fill")
                            }
                            .badge(appState.activeEmergencyEvents.count)
                            .tag(2)
                        
                        HealthCareHubView(appState: appState)
                            .tabItem {
                                Label("Kesehatan", systemImage: "heart.fill")
                            }
                            .tag(3)
                        
                        AccountAndBackendSettingsView(appState: appState)
                            .tabItem {
                                Label("Profil", systemImage: "person.crop.circle.fill")
                            }
                            .tag(4)
                        
                        EloraDevelopmentSimulationView(appState: appState)
                            .tabItem {
                                Label("Simulasi", systemImage: "wrench.and.screwdriver.fill")
                            }
                            .tag(5)
                    }
                }
            }
        }
        .tint(EloraTheme.primary)
        .preferredColorScheme(.light)
        #endif
    }
}

#if !os(watchOS)
struct EloraDevelopmentSimulationView: View {
    @Bindable var appState: EloraAppState
    @State private var customHeartRate: Double = 76
    @State private var customOxygen: Double = 98
    @State private var customSystolic: Double = 122
    @State private var customDiastolic: Double = 78
    @State private var customStress: Double = 24
    @State private var lastActionFeedback: String = "Siap melakukan simulasi & pengujian seluruh fitur aplikasi Elora."
    
    var body: some View {
        NavigationStack {
            ZStack {
                EloraTheme.background.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 20) {
                        feedbackHeaderBanner
                        
                        sosIncomingCallAndControlCard
                        
                        handGestureSensorSimulationCard
                        
                        allNotificationTesterCard
                        
                        walkingLocationSimulationCard
                        
                        healthAndFallDetectionCard
                        
                        elderlyProfileResetCard
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                }
            }
            .navigationTitle("Pusat Simulasi & Pengujian")
            .navigationBarTitleDisplayMode(.inline)
            .eloraPageHeaderLogo(subtitle: "Simulasi")
            .onAppear {
                customHeartRate = Double(appState.liveSimulatedHeartRate)
                customOxygen = Double(appState.liveSimulatedSpO2)
                customSystolic = Double(appState.liveSimulatedSystolic)
                customDiastolic = Double(appState.liveSimulatedDiastolic)
                customStress = Double(appState.liveSimulatedStress)
            }
        }
    }
    
    private var feedbackHeaderBanner: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                Label("Pusat Simulasi & Pengujian Fitur", systemImage: "testtube.2")
                    .font(.headline.bold())
                    .foregroundStyle(EloraTheme.primary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                Text("Notifikasi 1x")
                    .font(.caption2.bold())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(EloraTheme.primarySoft)
                    .foregroundStyle(EloraTheme.primary)
                    .clipShape(Capsule())
            }
            
            Text(lastActionFeedback)
                .font(.caption.weight(.medium))
                .foregroundStyle(.primary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(EloraTheme.primarySoft)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .eloraCard()
    }
    
    private var sosIncomingCallAndControlCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 8) {
                Label("SOS Darurat (1x Notifikasi + Dering Telepon)", systemImage: "phone.badge.waveform.fill")
                    .font(.headline.bold())
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                if appState.isSOSAlarmRinging {
                    Text("BERDERING")
                        .font(.caption2.bold())
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Color.red)
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                }
            }
            
            Text("Notifikasi SOS hanya muncul satu kali saja (tanpa pengulangan notifikasi bertubi-tubi), namun mengeluarkan suara dering berulang seperti panggilan telepon darurat hingga dimatikan oleh Keluarga atau Lansia.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            
            HStack(spacing: 12) {
                Button {
                    Task {
                        await appState.triggerWatchSOSButton(source: "Simulasi: SOS Darurat")
                    }
                    lastActionFeedback = "SOS Darurat dipicu: 1x Notifikasi + Suara Dering Telepon Berulang aktif."
                } label: {
                    Label("Picu SOS + Dering", systemImage: "sos.circle.fill")
                        .font(.caption.bold())
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .padding(.horizontal, 8)
                        .background(Color.red)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                
                Button {
                    Task {
                        await appState.triggerWatchNeedAssistanceButton(source: "Simulasi: Butuh Bantuan")
                    }
                    lastActionFeedback = "Butuh Bantuan dipicu: 1x Notifikasi + Suara Dering Panggilan Bantuan."
                } label: {
                    Label("Picu Butuh Bantuan", systemImage: "hand.raised.fill")
                        .font(.caption.bold())
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .padding(.horizontal, 8)
                        .background(EloraTheme.primary)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            
            VStack(spacing: 10) {
                HStack(spacing: 12) {
                    Button {
                        appState.turnOffActiveEmergency(by: "Keluarga (\(appState.currentUser.fullName))")
                        lastActionFeedback = "Keluarga mematikan SOS & Butuh Bantuan serta menghentikan suara dering."
                    } label: {
                        Label("Matikan (Oleh Keluarga)", systemImage: "checkmark.shield.fill")
                            .font(.caption.bold())
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .padding(.horizontal, 8)
                            .background(Color.green)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    
                    Button {
                        let elderlyName = appState.currentElderly?.fullName ?? "Lansia"
                        appState.turnOffActiveEmergency(by: "Lansia (\(elderlyName))")
                        lastActionFeedback = "Lansia mematikan SOS & Butuh Bantuan dari Apple Watch."
                    } label: {
                        Label("Matikan (Oleh Lansia)", systemImage: "applewatch.radiowaves.left.and.right")
                            .font(.caption.bold())
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .padding(.horizontal, 8)
                            .background(EloraTheme.primary)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                
                Button {
                    appState.silenceSOSRingingSoundOnly()
                    lastActionFeedback = "Suara dering telepon darurat dibisukan (status insiden tetap aktif)."
                } label: {
                    Label("Bisukan Suara Dering Saja", systemImage: "speaker.slash.fill")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(EloraTheme.primarySoft)
                        .foregroundStyle(EloraTheme.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .eloraCard()
    }
    
    private var handGestureSensorSimulationCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 8) {
                Label("Sensor Gerakan Tangan Lansia (Apple Watch)", systemImage: "hand.wave.fill")
                    .font(.headline.bold())
                    .foregroundStyle(EloraTheme.primary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                if let lastGesture = appState.lastDetectedHandGesture {
                    Text(lastGesture.shortLabel)
                        .font(.caption2.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(EloraTheme.primarySoft)
                        .foregroundStyle(EloraTheme.primary)
                        .clipShape(Capsule())
                }
            }
            
            Text("Lansia dapat memicu sinyal SOS, meminta Butuh Bantuan, atau mematikan panggilan darurat cukup melalui gerakan tangan tertentu pada sensor Apple Watch.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            
            VStack(spacing: 10) {
                ForEach(HandGestureTriggerType.allCases) { gesture in
                    Button {
                        Task {
                            await appState.triggerHandGestureSensor(gesture)
                        }
                        lastActionFeedback = "Sensor Gerakan Tangan: \(gesture.title) (\(gesture.sensorDescription))"
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: gesture.icon)
                                .font(.title3.bold())
                                .foregroundStyle(gesture == .wristShakeSOS ? .red : (gesture == .calmWaveCancel ? .green : EloraTheme.primary))
                                .frame(width: 40, height: 40)
                                .background(EloraTheme.primarySoft)
                                .clipShape(Circle())
                            
                            VStack(alignment: .leading, spacing: 4) {
                                Text(gesture.title)
                                    .font(.subheadline.bold())
                                    .foregroundStyle(.primary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(gesture.sensorDescription)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineSpacing(2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 6)
                            Image(systemName: "play.circle.fill")
                                .font(.title3)
                                .foregroundStyle(EloraTheme.primary)
                        }
                        .padding(14)
                        .background(EloraTheme.primarySoft.opacity(0.65))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .eloraCard()
    }
    
    private var allNotificationTesterCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 8) {
                Label("Uji Semua Jenis Notifikasi (1x Muncul)", systemImage: "bell.badge.fill")
                    .font(.headline.bold())
                    .foregroundStyle(EloraTheme.primary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                Button {
                    EloraNotificationAndHapticService.shared.resetIncidentDeduplication()
                    lastActionFeedback = "Riwayat kunci notifikasi di-reset. Anda dapat menguji ulang seluruh notifikasi."
                } label: {
                    Text("Reset Kunci")
                        .font(.caption2.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(EloraTheme.primarySoft)
                        .foregroundStyle(EloraTheme.primary)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            
            Text("Uji setiap kategori notifikasi. Setiap insiden memiliki pengunci unik sehingga hanya memunculkan 1 kali notifikasi tanpa pengulangan bertubi-tubi.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                notificationTestButton(
                    title: "Notifikasi SOS + Dering",
                    icon: "sos.circle.fill",
                    color: .red
                ) {
                    let key = "dev-sos"
                    EloraNotificationAndHapticService.shared.scheduleImmediatePushNotification(
                        title: "SOS Darurat Lansia",
                        body: "\(appState.currentElderly?.fullName ?? "Lansia") menekan tombol SOS darurat!",
                        category: "EMERGENCY",
                        isUrgent: true,
                        deduplicationKey: key,
                        startIncomingCallRingtone: true
                    )
                    lastActionFeedback = "Uji Notifikasi SOS Darurat (1x notifikasi + dering panggilan berulang) dikirim."
                }
                
                notificationTestButton(
                    title: "Notifikasi Butuh Bantuan",
                    icon: "hand.raised.fill",
                    color: EloraTheme.primary
                ) {
                    let key = "dev-assist"
                    EloraNotificationAndHapticService.shared.scheduleImmediatePushNotification(
                        title: "Lansia Butuh Bantuan",
                        body: "\(appState.currentElderly?.fullName ?? "Lansia") meminta bantuan pendamping keluarga.",
                        category: "EMERGENCY",
                        isUrgent: true,
                        deduplicationKey: key,
                        startIncomingCallRingtone: true
                    )
                    lastActionFeedback = "Uji Notifikasi Butuh Bantuan dikirim."
                }
                
                notificationTestButton(
                    title: "Notifikasi Deteksi Jatuh",
                    icon: "figure.fall",
                    color: .orange
                ) {
                    let key = "dev-fall"
                    EloraNotificationAndHapticService.shared.scheduleImmediatePushNotification(
                        title: "Deteksi Jatuh Keras (3.4G)",
                        body: "Sensor mendeteksi benturan jatuh pada \(appState.currentElderly?.fullName ?? "Lansia").",
                        category: "EMERGENCY",
                        isUrgent: true,
                        deduplicationKey: key,
                        startIncomingCallRingtone: true
                    )
                    lastActionFeedback = "Uji Notifikasi Deteksi Jatuh dikirim."
                }
                
                notificationTestButton(
                    title: "Notifikasi Anomali Vital",
                    icon: "waveform.path.ecg",
                    color: .purple
                ) {
                    let key = "dev-vital"
                    EloraNotificationAndHapticService.shared.scheduleImmediatePushNotification(
                        title: "Peringatan Tanda Vital",
                        body: "Detak jantung 135 BPM & SpO2 90% terdeteksi pada lansia.",
                        category: "HEALTH_ANOMALY",
                        isUrgent: true,
                        deduplicationKey: key,
                        startIncomingCallRingtone: false
                    )
                    lastActionFeedback = "Uji Notifikasi Anomali Kesehatan (1x notifikasi tanpa dering telepon) dikirim."
                }
                
                notificationTestButton(
                    title: "Pengingat Jadwal Obat",
                    icon: "pills.fill",
                    color: EloraTheme.primary
                ) {
                    let key = "dev-med"
                    EloraNotificationAndHapticService.shared.scheduleImmediatePushNotification(
                        title: "Waktunya Minum Obat",
                        body: "Amlodipine 5mg (1 Tablet sesudah makan).",
                        category: "MEDICATION_REMINDER",
                        isUrgent: false,
                        deduplicationKey: key
                    )
                    lastActionFeedback = "Uji Notifikasi Pengingat Jadwal Obat dikirim."
                }
                
                notificationTestButton(
                    title: "Pengingat Jadwal Makan",
                    icon: "fork.knife",
                    color: .green
                ) {
                    let key = "dev-meal"
                    EloraNotificationAndHapticService.shared.scheduleImmediatePushNotification(
                        title: "Waktunya Makan Lansia",
                        body: "Jadwal Makan Siang Rendah Garam & Air Putih.",
                        category: "MEAL_REMINDER",
                        isUrgent: false,
                        deduplicationKey: key
                    )
                    lastActionFeedback = "Uji Notifikasi Pengingat Jadwal Makan dikirim."
                }
                
                notificationTestButton(
                    title: "Notifikasi Keluar Zona Aman",
                    icon: "location.slash.fill",
                    color: .indigo
                ) {
                    let key = "dev-geofence"
                    EloraNotificationAndHapticService.shared.scheduleImmediatePushNotification(
                        title: "Keluar Area Aman",
                        body: "\(appState.currentElderly?.fullName ?? "Lansia") berada 420m di luar batas Rumah.",
                        category: "GEOFENCE_EXIT",
                        isUrgent: true,
                        deduplicationKey: key
                    )
                    lastActionFeedback = "Uji Notifikasi Keluar Zona Aman dikirim."
                }
                
                notificationTestButton(
                    title: "Hentikan Semua Dering",
                    icon: "phone.down.fill",
                    color: .gray
                ) {
                    EloraNotificationAndHapticService.shared.stopContinuousSOSRingtone(clearIncidentKey: true)
                    lastActionFeedback = "Dering telepon darurat dihentikan."
                }
            }
        }
        .eloraCard()
    }
    
    private func notificationTestButton(title: String, icon: String, color: Color, onTap: @escaping () -> Void) -> some View {
        Button {
            onTap()
        } label: {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: icon)
                    .font(.subheadline.bold())
                    .foregroundStyle(color)
                    .frame(width: 22)
                Text(title)
                    .font(.caption.bold())
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
            .background(EloraTheme.primarySoft)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }
    
    private var walkingLocationSimulationCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 8) {
                Label("Simulasi Lokasi Seolah Sedang Berjalan", systemImage: "figure.walk.circle.fill")
                    .font(.headline.bold())
                    .foregroundStyle(EloraTheme.primary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                Text(appState.isWalkingSimulationActive ? "SEDANG JALAN" : "BERHENTI")
                    .font(.caption2.bold())
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(appState.isWalkingSimulationActive ? Color.green.opacity(0.18) : EloraTheme.primarySoft)
                    .foregroundStyle(appState.isWalkingSimulationActive ? .green : .secondary)
                    .clipShape(Capsule())
            }
            
            if let loc = appState.latestLocation {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Posisi Saat Ini (Titik Rute #\(appState.currentWalkingWaypointIndex + 1)):")
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)
                    Text(loc.addressName)
                        .font(.subheadline.bold())
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(String(format: "Koordinat: %.5f, %.5f • %@", loc.latitude, loc.longitude, loc.statusLabel))
                        .font(.caption)
                        .foregroundStyle(EloraTheme.primary)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(EloraTheme.primarySoft)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            
            HStack(spacing: 12) {
                Button {
                    if appState.isWalkingSimulationActive {
                        appState.stopSimulatedWalkingMovement()
                        lastActionFeedback = "Simulasi lansia berjalan otomatis dihentikan."
                    } else {
                        appState.startSimulatedWalkingMovement()
                        lastActionFeedback = "Simulasi lansia berjalan otomatis dimulai (bergerak tiap 2.4 detik)."
                    }
                } label: {
                    Label(
                        appState.isWalkingSimulationActive ? "Hentikan Jalan Otomatis" : "Mulai Jalan Otomatis",
                        systemImage: appState.isWalkingSimulationActive ? "pause.circle.fill" : "figure.walk.motion"
                    )
                    .font(.caption.bold())
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .padding(.horizontal, 8)
                    .background(appState.isWalkingSimulationActive ? Color.red : EloraTheme.primary)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                
                Button {
                    appState.stepSimulatedWalkingLocation()
                    lastActionFeedback = "Lansia melangkah ke titik rute berikutnya: \(appState.latestLocation?.addressName ?? "-")"
                } label: {
                    Label("Maju 1 Titik", systemImage: "forward.step.fill")
                        .font(.caption.bold())
                        .padding(.horizontal, 16)
                        .padding(.vertical, 13)
                        .background(EloraTheme.primarySoft)
                        .foregroundStyle(EloraTheme.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .eloraCard()
    }
    
    private var healthAndFallDetectionCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Simulasi Kesehatan & Deteksi Jatuh", systemImage: "heart.text.square.fill")
                .font(.headline.bold())
                .foregroundStyle(EloraTheme.primary)
            
            HStack(spacing: 12) {
                Button {
                    Task {
                        await appState.triggerWatchFallDetection()
                    }
                    lastActionFeedback = "Simulasi Deteksi Jatuh (3.2G) dipicu! Notifikasi 1x & dering telepon aktif."
                } label: {
                    Label("Simulasi Lansia Jatuh", systemImage: "figure.fall")
                        .font(.caption.bold())
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .padding(.horizontal, 8)
                        .background(Color.orange)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                
                Button {
                    appState.cancelWatchFallAlertAsFine(resetTodayCount: true)
                    appState.turnOffActiveEmergency(by: "Reset Simulasi")
                    lastActionFeedback = "Deteksi jatuh & status darurat di-reset ke kondisi aman."
                } label: {
                    Label("Reset Status Aman", systemImage: "arrow.counterclockwise.circle.fill")
                        .font(.caption.bold())
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .padding(.horizontal, 8)
                        .background(EloraTheme.primarySoft)
                        .foregroundStyle(EloraTheme.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            
            Divider()
            
            Text("Skenario Sensor Kesehatan:")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(WatchHealthSimulationPreset.allCases) { preset in
                        Button {
                            appState.applyHealthSimulationPreset(preset)
                            customHeartRate = Double(appState.liveSimulatedHeartRate)
                            customOxygen = Double(appState.liveSimulatedSpO2)
                            customSystolic = Double(appState.liveSimulatedSystolic)
                            customDiastolic = Double(appState.liveSimulatedDiastolic)
                            customStress = Double(appState.liveSimulatedStress)
                            lastActionFeedback = "Skenario Kesehatan diterapkan: \(preset.rawValue)"
                        } label: {
                            Text(preset.rawValue)
                                .font(.caption.bold())
                                .padding(.horizontal, 14)
                                .padding(.vertical, 9)
                                .background(appState.activeHealthSimulationPreset == preset ? EloraTheme.primary : EloraTheme.primarySoft)
                                .foregroundStyle(appState.activeHealthSimulationPreset == preset ? .white : EloraTheme.primary)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            
            VStack(spacing: 10) {
                HStack {
                    Text("Detak Jantung: \(Int(customHeartRate)) BPM")
                        .font(.caption.bold())
                    Spacer()
                    Text("Oksigen Darah (SpO2): \(Int(customOxygen))%")
                        .font(.caption.bold())
                }
                Slider(value: $customHeartRate, in: 40...175, step: 1)
                    .tint(EloraTheme.primary)
                Slider(value: $customOxygen, in: 82...100, step: 1)
                    .tint(EloraTheme.primary)
                
                HStack {
                    Text("Tekanan Darah: \(Int(customSystolic))/\(Int(customDiastolic)) mmHg")
                        .font(.caption.bold())
                    Spacer()
                    Text("Tingkat Stres: \(Int(customStress))/100")
                        .font(.caption.bold())
                }
                Slider(value: $customSystolic, in: 85...195, step: 1)
                    .tint(EloraTheme.primary)
                
                Button {
                    appState.liveSimulatedHeartRate = Int(customHeartRate)
                    appState.liveSimulatedSpO2 = Int(customOxygen)
                    appState.liveSimulatedSystolic = Int(customSystolic)
                    appState.liveSimulatedDiastolic = Int(customDiastolic)
                    appState.liveSimulatedStress = Int(customStress)
                    appState.applyLiveSimulatedVitalsToHealthSamples()
                    Task {
                        await appState.syncWatchHealthDetection(
                            heartRate: customHeartRate,
                            spO2: customOxygen,
                            triggerAnomalyAlert: customHeartRate > 105 || customOxygen < 93
                        )
                    }
                    lastActionFeedback = "Tanda vital diterapkan: Jantung \(Int(customHeartRate)) BPM, SpO2 \(Int(customOxygen))%, Tensi \(Int(customSystolic))/\(Int(customDiastolic))."
                } label: {
                    Label("Terapkan Nilai Tanda Vital", systemImage: "waveform.path.ecg")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(EloraTheme.primary)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .eloraCard()
    }
    
    private var elderlyProfileResetCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Pengaturan Awal Profil Lansia", systemImage: "person.badge.minus")
                .font(.headline.bold())
                .foregroundStyle(EloraTheme.primary)
            
            Text("Sesuai kebutuhan awal, profil lansia hanya menyimpan Nama Lengkap terlebih dahulu sementara data lainnya (nama panggilan, golongan darah, rumah sakit rujukan, dokter, nomor BPJS, dan catatan medis) dikosongkan sampai diisi manual oleh keluarga.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            
            Button {
                appState.resetElderlyProfileToEmptyExceptName()
                lastActionFeedback = "Profil lansia dikosongkan: hanya Nama Lengkap (\(appState.currentElderly?.fullName ?? "-")) yang tersimpan, kolom lainnya kosong."
            } label: {
                Label("Kosongkan Data Profil Lansia (Kecuali Nama)", systemImage: "eraser.fill")
                    .font(.caption.bold())
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .padding(.horizontal, 10)
                    .background(EloraTheme.primarySoft)
                    .foregroundStyle(EloraTheme.primary)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .eloraCard()
    }
}
#endif

#Preview("ELORA (iOS & watchOS)") {
    ContentView()
}
