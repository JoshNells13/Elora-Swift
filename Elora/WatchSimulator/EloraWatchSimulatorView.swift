import SwiftUI

struct EloraWatchSimulatorView: View {
    @Bindable var appState: EloraAppState
    @State private var watchScreen: WatchScreenMode = .sos
    @State private var showingSOSConfirmation = false
    
    // Original Warm Orange High-Contrast Palette for Apple Watch Readability
    private let background = Color(red: 0.99, green: 0.98, blue: 0.96)
    private let inkPrimary = Color(red: 0.08, green: 0.09, blue: 0.12)
    private let inkSecondary = Color(red: 0.28, green: 0.30, blue: 0.35)
    private let brandOrange = Color(red: 0.91, green: 0.36, blue: 0.02)
    private let brandOrangeSoft = Color(red: 1.00, green: 0.94, blue: 0.88)
    private let cardBorder = Color(red: 0.93, green: 0.75, blue: 0.58)
    private let dangerRed = Color(red: 0.84, green: 0.09, blue: 0.14)
    private let dangerRedSoft = Color(red: 1.00, green: 0.92, blue: 0.92)
    private let safeGreen = Color(red: 0.06, green: 0.54, blue: 0.25)
    private let safeGreenSoft = Color(red: 0.90, green: 0.98, blue: 0.92)
    
    enum WatchScreenMode: String, CaseIterable {
        case sos = "Tombol SOS"
        case healthDetection = "Deteksi Kesehatan"
        case fallDetection = "Deteksi Jatuh"
        
        var shortLabel: String {
            switch self {
            case .sos: return "SOS"
            case .healthDetection: return "Vital"
            case .fallDetection: return "Jatuh"
            }
        }
        
        var icon: String {
            switch self {
            case .sos: return "sos.circle.fill"
            case .healthDetection: return "heart.fill"
            case .fallDetection: return "figure.fall"
            }
        }
    }
    
    private var currentHeartRateValue: String {
        if let hr = appState.healthSamples.first(where: { $0.metric == .heartRate }),
           hr.numericValue != nil {
            return hr.formattedValue
        }
        return "\(appState.liveSimulatedHeartRate)"
    }
    
    private var currentSpO2Value: String {
        if let spo2 = appState.healthSamples.first(where: { $0.metric == .spO2 }),
           spo2.numericValue != nil {
            return spo2.formattedValue
        }
        return "\(appState.liveSimulatedSpO2)"
    }
    
    private var currentStressValue: String {
        if let stress = appState.healthSamples.first(where: { $0.metric == .stressLevel }),
           let val = stress.numericValue {
            return "\(Int(val))"
        }
        return "\(appState.liveSimulatedStress)"
    }
    
    private var currentStressStatus: String {
        let val = Double(appState.liveSimulatedStress)
        return val <= 40 ? "Tenang" : (val <= 70 ? "Sedang" : "Tinggi")
    }
    
    private var currentSleepValue: String {
        if let sleep = appState.healthSamples.first(where: { $0.metric == .sleep }),
           sleep.numericValue != nil {
            return sleep.formattedValue
        }
        return String(format: "%.1f", appState.liveSimulatedSleep)
    }
    
    private var isFallIncidentRecorded: Bool {
        appState.activeEmergencyEvents.contains(where: { $0.eventType == .fallSuspected }) || appState.isWatchFallAlertPending
    }
    
    private var formattedSpacedPairingCode: String {
        let chars = Array(appState.currentWatchPairingCode)
        guard chars.count == 6 else { return appState.currentWatchPairingCode }
        return "\(String(chars[0...2])) \(String(chars[3...5]))"
    }
    
    var body: some View {
        ZStack {
            background.ignoresSafeArea()
            
            VStack(spacing: 8) {
                // Top Watch Header
                HStack(spacing: 6) {
                    Image("AppLogo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 20, height: 20)
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    Text("ELORA")
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .foregroundStyle(brandOrange)
                    Spacer()
                    HStack(spacing: 5) {
                        Circle()
                            .fill(appState.isWatchPaired ? (appState.deviceStatus.connectionState == .online ? safeGreen : brandOrange) : dangerRed)
                            .frame(width: 7, height: 7)
                        Text(appState.isWatchPaired ? (appState.currentElderly?.nickname.isEmpty == false ? (appState.currentElderly?.nickname ?? "Tersambung") : (appState.currentElderly?.fullName ?? "Tersambung")) : "Belum Sambung")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(appState.isWatchPaired ? inkPrimary : dangerRed)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(appState.isWatchPaired ? safeGreenSoft : dangerRedSoft)
                    .clipShape(Capsule())
                }
                .padding(.horizontal, 12)
                .padding(.top, 8)
                
                if !appState.isWatchPaired {
                    unpairedWatchCodeContent
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                } else {
                    // Active Vibration / Haptic Alert Banner on Watch
                    if let vibrationBanner = appState.activeWatchVibrationBanner {
                        HStack(spacing: 6) {
                            Image(systemName: "applewatch.radiowaves.left.and.right")
                                .font(.caption.bold())
                                .symbolEffect(.pulse)
                            Text(vibrationBanner)
                                .font(.system(size: 11, weight: .bold))
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer()
                            Button {
                                appState.activeWatchVibrationBanner = nil
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.caption)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(inkPrimary)
                        .foregroundStyle(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .padding(.horizontal, 12)
                    }
                    
                    // 3-Pill High-Contrast Navigation Bar (SOS | Vital | Jatuh)
                    HStack(spacing: 6) {
                        ForEach(WatchScreenMode.allCases, id: \.self) { mode in
                            let isSelected = (watchScreen == mode)
                            let activeColor = (mode == .sos) ? dangerRed : brandOrange
                            Button {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    watchScreen = mode
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: mode.icon)
                                        .font(.system(size: 12, weight: .bold))
                                    Text(mode.shortLabel)
                                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(isSelected ? activeColor : brandOrangeSoft)
                                .foregroundStyle(isSelected ? Color.white : inkPrimary)
                                .clipShape(Capsule())
                                .overlay(
                                    Capsule()
                                        .stroke(isSelected ? activeColor : cardBorder, lineWidth: 1.1)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 12)
                    
                    ScrollView {
                        VStack(spacing: 10) {
                            switch watchScreen {
                            case .sos:
                                watchSOSContent
                            case .healthDetection:
                                watchHealthDetectionContent
                            case .fallDetection:
                                watchFallDetectionContent
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                    }
                }
            }
        }
        .preferredColorScheme(.light)
    }
    
    // MARK: - 0. Layar Kode Penyambungan Apple Watch (Responsive & Mudah Dibaca)
    
    private var unpairedWatchCodeContent: some View {
        ScrollView {
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    ZStack {
                        Circle()
                            .fill(brandOrangeSoft)
                            .frame(width: 34, height: 34)
                        Image(systemName: "applewatch.radiowaves.left.and.right")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(brandOrange)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Sambungkan ke HP")
                            .font(.system(size: 14, weight: .black, design: .rounded))
                            .foregroundStyle(inkPrimary)
                        Text("Ketik 6 digit kode ini di aplikasi ELORA pada HP:")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                }
                
                // Dynamic Rotating 6-Digit Pairing Code Box
                VStack(spacing: 8) {
                    Text("KODE PENYAMBUNGAN JAM")
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundStyle(brandOrange)
                        .tracking(0.8)
                    
                    Text(formattedSpacedPairingCode)
                        .font(.system(size: 28, weight: .black, design: .monospaced))
                        .foregroundStyle(inkPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.vertical, 10)
                        .padding(.horizontal, 14)
                        .frame(maxWidth: .infinity)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(brandOrange, lineWidth: 1.8)
                        )
                    
                    HStack(spacing: 5) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(brandOrange)
                        Text("Berubah otomatis dalam \(appState.watchPairingCodeCountdown) dtk")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(inkSecondary)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity)
                .background(brandOrangeSoft)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(cardBorder, lineWidth: 1.3)
                )
                
                Button {
                    appState.regenerateWatchPairingCode()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.clockwise")
                        Text("Acak Kode Baru")
                    }
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(brandOrange)
                    .foregroundStyle(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
        }
    }
    
    // MARK: - 1. Tombol SOS Darurat
    
    private var watchSOSContent: some View {
        VStack(spacing: 10) {
            if showingSOSConfirmation {
                VStack(spacing: 9) {
                    Text("Kirim Sinyal Darurat SOS ke Keluarga?")
                        .font(.system(size: 14, weight: .heavy, design: .rounded))
                        .foregroundStyle(inkPrimary)
                        .multilineTextAlignment(.center)
                    
                    Button {
                        showingSOSConfirmation = false
                        Task {
                            await appState.triggerWatchSOSButton()
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "sos.circle.fill")
                            Text("YA, KIRIM SOS")
                        }
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(dangerRed)
                        .foregroundStyle(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    
                    Button {
                        showingSOSConfirmation = false
                    } label: {
                        Text("Batal")
                            .font(.system(size: 12, weight: .bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(Color.white)
                            .foregroundStyle(inkPrimary)
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .stroke(cardBorder, lineWidth: 1.1)
                            )
                    }
                    .buttonStyle(.plain)
                }
                .padding(12)
                .background(dangerRedSoft)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(dangerRed.opacity(0.4), lineWidth: 1.5)
                )
            } else {
                Button {
                    showingSOSConfirmation = true
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: "sos.circle.fill")
                            .font(.system(size: 36, weight: .black))
                            .foregroundStyle(Color.white)
                        Text("TEKAN TOMBOL SOS")
                            .font(.system(size: 15, weight: .black, design: .rounded))
                            .foregroundStyle(Color.white)
                        Text("Panggil Bantuan Keluarga")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color.white.opacity(0.95))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        LinearGradient(
                            colors: [dangerRed, Color(red: 0.72, green: 0.05, blue: 0.10)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: dangerRed.opacity(0.25), radius: 5, y: 2)
                }
                .buttonStyle(.plain)
            }
            
            if let receipt = appState.lastWatchSOSReceipt, receipt.isDeliveredToServer {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(safeGreen)
                    Text("Sinyal SOS Terkirim ke Server Keluarga")
                        .font(.system(size: 11, weight: .heavy))
                        .foregroundStyle(inkPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(9)
                .frame(maxWidth: .infinity)
                .background(safeGreenSoft)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            }
            
            // Tombol Butuh Bantuan & Matikan SOS
            VStack(spacing: 7) {
                Button {
                    Task {
                        await appState.triggerWatchNeedAssistanceButton()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "hand.raised.fill")
                        Text("Butuh Bantuan Keluarga")
                    }
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(brandOrange)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                
                if !appState.activeEmergencyEvents.isEmpty || appState.isSOSAlarmRinging {
                    Button {
                        appState.turnOffActiveEmergency(by: "Lansia (Apple Watch)")
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "phone.down.fill")
                            Text("Matikan SOS / Kondisi Saya Aman")
                        }
                        .font(.system(size: 12, weight: .black, design: .rounded))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(safeGreen)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            
            // Sensor Gerakan Tangan Lansia (Vertical / spacious buttons so text isn't cramped)
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Image(systemName: "hand.wave.fill")
                        .foregroundStyle(brandOrange)
                    Text("Sensor Gerakan Tangan Lansia")
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .foregroundStyle(inkPrimary)
                    Spacer()
                }
                
                VStack(spacing: 6) {
                    Button {
                        Task {
                            await appState.triggerHandGestureSensor(.wristShakeSOS)
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "hand.raised.brakesignal")
                                .font(.system(size: 13, weight: .bold))
                            Text("Goyang Pergelangan 3x (Kirim SOS)")
                                .font(.system(size: 11, weight: .heavy))
                            Spacer()
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 10)
                        .background(dangerRedSoft)
                        .foregroundStyle(dangerRed)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    
                    Button {
                        Task {
                            await appState.triggerHandGestureSensor(.doubleClenchAssist)
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "hand.tap.fill")
                                .font(.system(size: 13, weight: .bold))
                            Text("Kepal Tangan 2x (Butuh Bantuan)")
                                .font(.system(size: 11, weight: .heavy))
                            Spacer()
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 10)
                        .background(Color.white)
                        .foregroundStyle(brandOrange)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(cardBorder, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    
                    Button {
                        Task {
                            await appState.triggerHandGestureSensor(.calmWaveCancel)
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "hand.thumbsup.fill")
                                .font(.system(size: 13, weight: .bold))
                            Text("Usap Pelan (Matikan SOS / Aman)")
                                .font(.system(size: 11, weight: .heavy))
                            Spacer()
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 10)
                        .background(safeGreenSoft)
                        .foregroundStyle(safeGreen)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(10)
            .background(brandOrangeSoft)
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .stroke(cardBorder, lineWidth: 1)
            )
            
            // Quick Status Strip for Health Detection & Fall Detection
            HStack(spacing: 8) {
                Button {
                    watchScreen = .healthDetection
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 4) {
                            Image(systemName: "heart.fill")
                                .foregroundStyle(dangerRed)
                            Text("\(currentHeartRateValue) BPM")
                                .foregroundStyle(inkPrimary)
                                .lineLimit(1)
                        }
                        .font(.system(size: 12, weight: .black, design: .rounded))
                        
                        Text("SpO2 \(currentSpO2Value)% • Aktif")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(safeGreen)
                            .lineLimit(1)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(brandOrangeSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .stroke(cardBorder, lineWidth: 1.1)
                    )
                }
                .buttonStyle(.plain)
                
                Button {
                    watchScreen = .fallDetection
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 4) {
                            Image(systemName: "figure.fall")
                                .foregroundStyle(isFallIncidentRecorded ? dangerRed : safeGreen)
                            Text(isFallIncidentRecorded ? "Jatuh!" : "Aman")
                                .foregroundStyle(isFallIncidentRecorded ? dangerRed : inkPrimary)
                                .lineLimit(1)
                        }
                        .font(.system(size: 12, weight: .black, design: .rounded))
                        
                        Text("Sensor Jatuh")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(inkSecondary)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(brandOrangeSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .stroke(cardBorder, lineWidth: 1.1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }
    
    // MARK: - 2. Deteksi Kesehatan (Sensor Vital Otomatis)
    
    private var watchHealthDetectionContent: some View {
        VStack(spacing: 10) {
            // Live Sync Pill
            HStack(spacing: 6) {
                Circle()
                    .fill(safeGreen)
                    .frame(width: 7, height: 7)
                Text("Sinkron Otomatis ke HP Keluarga")
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .foregroundStyle(inkPrimary)
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(safeGreenSoft)
            .clipShape(Capsule())
            
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                simulatorMetricTile(
                    title: "Jantung",
                    value: currentHeartRateValue,
                    unit: "BPM",
                    icon: "heart.fill",
                    iconColor: dangerRed
                )
                simulatorMetricTile(
                    title: "Oksigen",
                    value: "\(currentSpO2Value)%",
                    unit: "SpO2",
                    icon: "lungs.fill",
                    iconColor: brandOrange
                )
                simulatorMetricTile(
                    title: "Stres HRV",
                    value: currentStressValue,
                    unit: currentStressStatus,
                    icon: "brain.head.profile.fill",
                    iconColor: brandOrange
                )
                simulatorMetricTile(
                    title: "Tidur",
                    value: currentSleepValue,
                    unit: "Jam/Mlm",
                    icon: "bed.double.fill",
                    iconColor: safeGreen
                )
            }
            
            if let prompt = appState.activeWatchHealthCheckPrompt {
                VStack(spacing: 8) {
                    Text("Apakah Anda merasa baik-baik saja?")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundStyle(inkPrimary)
                        .multilineTextAlignment(.center)
                    
                    Button {
                        Task {
                            await appState.respondToWatchHealthCheck(eventId: prompt.id, isFeelingFine: true)
                        }
                    } label: {
                        Text("Saya Baik-Baik Saja")
                            .font(.system(size: 12, weight: .black))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(safeGreen)
                            .foregroundStyle(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    
                    Button {
                        Task {
                            await appState.respondToWatchHealthCheck(eventId: prompt.id, isFeelingFine: false)
                        }
                    } label: {
                        Text("Butuh Bantuan SOS")
                            .font(.system(size: 12, weight: .black))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(dangerRed)
                            .foregroundStyle(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                .padding(10)
                .background(dangerRedSoft)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
    }
    
    private func simulatorMetricTile(title: String, value: String, unit: String, icon: String, iconColor: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(iconColor)
                Text(title)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(inkSecondary)
                    .lineLimit(1)
            }
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .foregroundStyle(inkPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(unit)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(inkSecondary)
                    .lineLimit(1)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(brandOrangeSoft)
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(cardBorder, lineWidth: 1.1)
        )
    }
    
    // MARK: - 3. Deteksi Jatuh
    
    private var watchFallDetectionContent: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(isFallIncidentRecorded ? dangerRedSoft : safeGreenSoft)
                        .frame(width: 34, height: 34)
                    Image(systemName: isFallIncidentRecorded ? "figure.fall" : "checkmark.shield.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(isFallIncidentRecorded ? dangerRed : safeGreen)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(isFallIncidentRecorded ? "Insiden Jatuh Terdeteksi!" : "Sensor Deteksi Jatuh Aktif")
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .foregroundStyle(isFallIncidentRecorded ? dangerRed : inkPrimary)
                    Text("Pemantauan gerakan & benturan 24 jam")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(inkSecondary)
                }
                Spacer()
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(brandOrangeSoft)
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .stroke(cardBorder, lineWidth: 1.1)
            )
            
            if appState.isWatchFallAlertPending {
                VStack(spacing: 8) {
                    Text("Terdeteksi Jatuh! Kirim sinyal darurat ke keluarga?")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundStyle(inkPrimary)
                        .multilineTextAlignment(.center)
                    
                    Button {
                        Task {
                            await appState.triggerWatchFallDetection()
                        }
                    } label: {
                        Text("KIRIM DARURAT JATUH")
                            .font(.system(size: 12, weight: .black, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(dangerRed)
                            .foregroundStyle(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    
                    Button {
                        appState.cancelWatchFallAlertAsFine()
                    } label: {
                        Text("Saya Baik-Baik Saja")
                            .font(.system(size: 12, weight: .bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(Color.white)
                            .foregroundStyle(inkPrimary)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(cardBorder, lineWidth: 1.1)
                            )
                    }
                    .buttonStyle(.plain)
                }
                .padding(10)
                .background(dangerRedSoft)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            } else {
                Button {
                    Task {
                        await appState.triggerWatchFallDetection()
                    }
                } label: {
                    Label("Laporkan Insiden Jatuh", systemImage: "figure.fall")
                        .font(.system(size: 12, weight: .black, design: .rounded))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(dangerRed)
                        .foregroundStyle(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

#Preview("Tampilan ELORA Watch (SOS, Kesehatan & Jatuh)") {
    EloraWatchSimulatorView(appState: EloraAppState())
        .frame(width: 240, height: 290)
}
