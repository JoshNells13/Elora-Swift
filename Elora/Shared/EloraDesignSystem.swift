import SwiftUI

enum EloraTheme {
    // Primary Orange & Clean White Theme (Original Brand Theme)
    static let primary = Color(red: 0.98, green: 0.45, blue: 0.09)
    static let primarySoft = Color(red: 1.0, green: 0.95, blue: 0.90)
    static let surface = Color.white
    static let background = Color(red: 0.98, green: 0.98, blue: 0.99)
    static let cardBorder = Color.orange.opacity(0.16)
    
    // Text Palette
    static let textPrimary = Color(red: 0.13, green: 0.13, blue: 0.14)
    static let textSecondary = Color(red: 0.40, green: 0.42, blue: 0.47)
    
    // Semantic Colors
    static let danger = Color.red
    static let dangerSoft = Color(red: 1.00, green: 0.91, blue: 0.92)
    static let warning = Color.orange
    static let warningSoft = Color(red: 0.99, green: 0.94, blue: 0.86)
    static let success = Color.green
    static let successSoft = Color(red: 0.90, green: 0.97, blue: 0.94)
    static let info = Color.orange
    static let infoSoft = Color(red: 1.0, green: 0.95, blue: 0.90)
}

struct EloraCardModifier: ViewModifier {
    var borderColor: Color = EloraTheme.cardBorder
    var backgroundColor: Color = Color.white
    
    func body(content: Content) -> some View {
        content
            .padding(20)
            .background(backgroundColor)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(borderColor, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.03), radius: 10, x: 0, y: 4)
    }
}

extension View {
    func eloraCard(borderColor: Color = EloraTheme.cardBorder, backgroundColor: Color = Color.white) -> some View {
        modifier(EloraCardModifier(borderColor: borderColor, backgroundColor: backgroundColor))
    }
    
    func eloraPageHeaderLogo(subtitle: String? = nil) -> some View {
        toolbar {
            ToolbarItem(placement: .topBarLeading) {
                EloraBrandLogoBar(subtitle: subtitle)
            }
        }
    }
    
    func eloraDismissKeyboard() {
        #if canImport(UIKit) && !os(watchOS)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #endif
    }
    
    @ViewBuilder
    func eloraKeyboardDismissToolbar() -> some View {
        #if os(watchOS)
        self
        #else
        toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Selesai") {
                    eloraDismissKeyboard()
                }
                .font(.subheadline.bold())
                .foregroundStyle(EloraTheme.primary)
            }
        }
        #endif
    }
}

// MARK: - User Feedback Banner & Inline Validation Components (Types defined in EloraAppState.swift)

struct EloraUserFeedbackBannerView: View {
    let feedback: EloraUserFeedback
    let onDismiss: () -> Void
    
    private var accentColor: Color {
        switch feedback.type {
        case .success: return .green
        case .error: return .red
        case .warning: return .orange
        case .info: return EloraTheme.primary
        }
    }
    
    private var backgroundColor: Color {
        switch feedback.type {
        case .success: return EloraTheme.successSoft
        case .error: return EloraTheme.dangerSoft
        case .warning: return EloraTheme.warningSoft
        case .info: return EloraTheme.primarySoft
        }
    }
    
    private var iconName: String {
        switch feedback.type {
        case .success: return "checkmark.circle.fill"
        case .error: return "exclamationmark.triangle.fill"
        case .warning: return "exclamationmark.circle.fill"
        case .info: return "info.circle.fill"
        }
    }
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: iconName)
                .font(.title3.weight(.bold))
                .foregroundStyle(accentColor)
                .padding(.top, 1)
            
            VStack(alignment: .leading, spacing: 3) {
                Text(feedback.title)
                    .font(.subheadline.bold())
                    .foregroundStyle(accentColor)
                    .fixedSize(horizontal: false, vertical: true)
                Text(feedback.message)
                    .font(.caption)
                    .foregroundStyle(EloraTheme.textPrimary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            
            Spacer(minLength: 4)
            
            Button(action: onDismiss) {
                Image(systemName: "xmark.circle.fill")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Tutup pesan")
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(backgroundColor)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(accentColor.opacity(0.3), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.06), radius: 8, x: 0, y: 3)
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}

struct EloraInlineFormMessageView: View {
    let message: String?
    var isError: Bool = true
    
    var body: some View {
        if let message, !message.isEmpty {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                    .foregroundStyle(isError ? .red : .green)
                    .padding(.top, 1)
                Text(message)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(isError ? .red : .green)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background((isError ? Color.red : Color.green).opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }
}

struct EloraBrandLogoBar: View {
    var subtitle: String? = nil
    var logoSize: CGFloat = 30
    
    var body: some View {
        HStack(spacing: 8) {
            Image("AppLogo")
                .resizable()
                .scaledToFit()
                .frame(width: logoSize, height: logoSize)
                .clipShape(RoundedRectangle(cornerRadius: logoSize * 0.24, style: .continuous))
                .shadow(color: EloraTheme.primary.opacity(0.18), radius: 4, x: 0, y: 2)
            
            VStack(alignment: .leading, spacing: 0) {
                Text("ELORA")
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(EloraTheme.primary)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct FreshnessBadge: View {
    let freshness: DataFreshness
    
    var color: Color {
        switch freshness {
        case .fresh: return .green
        case .stale: return EloraTheme.primary
        case .unavailable: return .secondary
        }
    }
    
    var icon: String {
        switch freshness {
        case .fresh: return "checkmark.circle.fill"
        case .stale: return "clock.fill"
        case .unavailable: return "slash.circle.fill"
        }
    }
    
    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
            Text(freshness.rawValue)
                .fontWeight(.semibold)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.caption2)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(color.opacity(0.12))
        .foregroundStyle(color)
        .clipShape(Capsule())
    }
}

struct SensorStatusBadge: View {
    let status: SensorAvailabilityStatus
    
    var color: Color {
        switch status {
        case .supportedAndAuthorized: return .green
        case .permissionDenied: return .red
        case .hardwareUnsupported: return .gray
        case .unvalidated: return EloraTheme.primary
        }
    }
    
    var body: some View {
        Text(status.rawValue)
            .font(.caption2.weight(.semibold))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(color.opacity(0.12))
            .foregroundStyle(color)
            .clipShape(Capsule())
    }
}

struct EmergencyStateBadge: View {
    let state: EmergencyEventState
    
    var color: Color {
        switch state {
        case .open: return .red
        case .acknowledged: return EloraTheme.primary
        case .resolved: return .green
        case .cancelled, .expired: return .secondary
        }
    }
    
    var body: some View {
        Text(state.displayName)
            .font(.caption.weight(.bold))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(color.opacity(0.14))
            .foregroundStyle(color)
            .clipShape(Capsule())
    }
}

struct UnvalidatedHardwareNotice: View {
    let text: String
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "info.circle.fill")
                .foregroundStyle(EloraTheme.primary)
            Text(text)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(EloraTheme.primarySoft)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

// MARK: - Persistent Incoming-Call Style SOS / Butuh Bantuan Ringing Banner

struct EloraSOSRingingCallBannerView: View {
    @Bindable var appState: EloraAppState
    @State private var pulseRing = false
    
    var body: some View {
        if appState.isSOSAlarmRinging || !appState.activeEmergencyEvents.isEmpty {
            let activeEvent = appState.activeEmergencyEvents.first
            let currentTier = activeEvent?.currentEscalationIndex ?? 0
            let u1Name = appState.user1Name.isEmpty ? "Pendamping Utama" : appState.user1Name
            let u2Name = appState.user2Name.isEmpty ? "Anggota Keluarga" : appState.user2Name
            
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.22))
                            .frame(width: 46, height: 46)
                            .scaleEffect(pulseRing ? 1.15 : 0.94)
                        Image(systemName: appState.isSOSAlarmRinging ? "phone.badge.waveform.fill" : "exclamationmark.triangle.fill")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                    }
                    
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(appState.isSOSAlarmRinging ? "DERING DARURAT AKTIF" : "STATUS DARURAT AKTIF")
                                .font(.caption2.weight(.black))
                                .foregroundStyle(.white.opacity(0.95))
                            
                            Text(currentTier == 0 ? "• \(u1Name)" : "• \(u2Name) SIAP")
                                .font(.caption2.weight(.black))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Color.white.opacity(0.22))
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                        }
                        
                        Text(appState.activeAlarmTitle.isEmpty ? (activeEvent?.triggerTitle ?? "Peringatan Darurat Lansia") : appState.activeAlarmTitle)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                        
                        Text(currentTier == 1
                             ? "\(u1Name) belum dapat merespons. Peringatan kini dialihkan ke \(u2Name) (Pendamping Keluarga • Tersambung ke Apple Watch)."
                             : (appState.activeAlarmSubtitle.isEmpty ? (activeEvent?.triggerReason ?? "Keluarga atau lansia dapat mematikan peringatan ini jika kondisi sudah aman.") : appState.activeAlarmSubtitle))
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.92))
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                
                VStack(spacing: 8) {
                    if let ev = activeEvent, ev.state == .open {
                        if ev.currentEscalationIndex == 0 {
                            Button {
                                appState.escalateToNextTier(eventId: ev.id)
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "person.2.wave.2.fill")
                                        .font(.caption.weight(.bold))
                                    Text("Pendamping Utama Tidak Merespons → Alihkan ke \(u2Name)")
                                        .font(.caption.weight(.bold))
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .padding(.horizontal, 10)
                                .background(Color.white.opacity(0.22))
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        } else if ev.currentEscalationIndex == 1 {
                            Button {
                                appState.acknowledgeEvent(eventId: ev.id, asUser2: true)
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "checkmark.shield.fill")
                                        .font(.caption.weight(.bold))
                                    Text("\(u2Name) Siap Menangani Sekarang")
                                        .font(.caption.weight(.bold))
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .padding(.horizontal, 10)
                                .background(Color.white.opacity(0.24))
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    
                    Button {
                        let responderTag = appState.activeCaregiverSlot == 2 ? u2Name : (appState.currentUser.fullName.isEmpty ? u1Name : appState.currentUser.fullName)
                        appState.turnOffActiveEmergency(by: "Keluarga (\(responderTag))")
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "phone.down.circle.fill")
                                .font(.subheadline.weight(.bold))
                            Text("Matikan SOS & Butuh Bantuan (Kondisi Aman)")
                                .font(.caption.weight(.bold))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .padding(.horizontal, 12)
                        .background(Color.white)
                        .foregroundStyle(EloraTheme.danger)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    
                    if appState.isSOSAlarmRinging {
                        Button {
                            appState.silenceSOSRingingSoundOnly()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "speaker.slash.fill")
                                Text("Bisukan Suara Dering Saja")
                            }
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(Color.white.opacity(0.18))
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(16)
            .background(
                LinearGradient(
                    colors: [EloraTheme.danger, Color(red: 0.75, green: 0.12, blue: 0.16)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: EloraTheme.danger.opacity(0.28), radius: 10, x: 0, y: 4)
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.85).repeatForever(autoreverses: true)) {
                    pulseRing = true
                }
            }
        }
    }
}

// MARK: - Splash Screen, Skeleton Loading & Auth Views

struct EloraSkeletonBlock: View {
    var height: CGFloat = 20
    var cornerRadius: CGFloat = 10
    @State private var isAnimating = false
    
    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [
                        EloraTheme.primarySoft.opacity(0.45),
                        EloraTheme.primary.opacity(0.18),
                        EloraTheme.primarySoft.opacity(0.45)
                    ],
                    startPoint: isAnimating ? .leading : .trailing,
                    endPoint: isAnimating ? .trailing : .leading
                )
            )
            .frame(height: height)
            .onAppear {
                withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
                    isAnimating = true
                }
            }
    }
}

struct EloraSkeletonDashboardView: View {
    var body: some View {
        VStack(spacing: 22) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    Circle()
                        .fill(EloraTheme.primarySoft)
                        .frame(width: 54, height: 54)
                    VStack(alignment: .leading, spacing: 8) {
                        EloraSkeletonBlock(height: 18, cornerRadius: 8)
                            .frame(width: 160)
                        EloraSkeletonBlock(height: 14, cornerRadius: 6)
                            .frame(width: 110)
                    }
                    Spacer()
                }
                EloraSkeletonBlock(height: 44, cornerRadius: 14)
            }
            .eloraCard()
            
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                ForEach(0..<4, id: \.self) { _ in
                    VStack(alignment: .leading, spacing: 12) {
                        EloraSkeletonBlock(height: 16, cornerRadius: 6)
                            .frame(width: 80)
                        EloraSkeletonBlock(height: 32, cornerRadius: 8)
                        EloraSkeletonBlock(height: 12, cornerRadius: 6)
                    }
                    .eloraCard()
                }
            }
            
            VStack(alignment: .leading, spacing: 14) {
                EloraSkeletonBlock(height: 18, cornerRadius: 8)
                    .frame(width: 140)
                EloraSkeletonBlock(height: 60, cornerRadius: 14)
                EloraSkeletonBlock(height: 44, cornerRadius: 12)
            }
            .eloraCard()
        }
    }
}

struct EloraSplashScreenView: View {
    @State private var pulse = false
    
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color.white, EloraTheme.primarySoft],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            
            VStack(spacing: 22) {
                Spacer()
                
                Image("SplashScreenLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 230, maxHeight: 230)
                    .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
                    .scaleEffect(pulse ? 1.03 : 0.96)
                
                Spacer()
                
                VStack(spacing: 10) {
                    ProgressView()
                        .tint(EloraTheme.primary)
                    Text("Menyiapkan Layanan Keluarga")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(EloraTheme.primary)
                }
                .padding(.bottom, 36)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}

struct EloraAuthenticationView: View {
    @Bindable var appState: EloraAppState
    @State private var isRegisterMode: Bool = false
    /// When true in registration mode, the caregiver does NOT enter an elderly name and instead joins an existing elderly profile via random Family Invitation Code (User 2)
    @State private var isJoiningExistingElderly: Bool = false
    
    private enum AuthField: Hashable {
        case fullName
        case email
        case phone
        case password
        case elderlyName
        case invitationCode
        case relationship
    }
    
    @FocusState private var focusedField: AuthField?
    
    // Form Inputs (Connected to Live Backend Account)
    @State private var fullName: String = ""
    @State private var email: String = ""
    @State private var phone: String = ""
    @State private var password: String = ""
    @State private var elderlyName: String = "Opa Sudirman"
    @State private var invitationCode: String = ""
    @State private var relationship: String = "Anak Kandung"
    @State private var isSubmitting: Bool = false
    @State private var authTask: Task<Void, Never>? = nil
    
    private var isAuthBusy: Bool {
        isSubmitting || appState.isAuthenticating
    }
    
    var body: some View {
        ZStack {
            EloraTheme.background.ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: 24) {
                    if let feedback = appState.userFeedback {
                        EloraUserFeedbackBannerView(feedback: feedback) {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                appState.userFeedback = nil
                            }
                        }
                    }
                    
                    // Header Logo & Title
                    VStack(spacing: 12) {
                        Image("AppLogo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 88, height: 88)
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .shadow(color: EloraTheme.primary.opacity(0.2), radius: 10, x: 0, y: 4)
                        
                        Text("ELORA")
                            .font(.system(size: 30, weight: .heavy, design: .rounded))
                            .foregroundStyle(EloraTheme.primary)
                        
                        Text(isRegisterMode ? "Daftar Akun Keluarga & Lansia" : "Masuk ke Aplikasi Keluarga ELORA")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .lineSpacing(3)
                    }
                    .padding(.top, 16)
                    
                    // Mode Switcher Pill (Masuk / Daftar)
                    HStack(spacing: 10) {
                        Button {
                            guard !isAuthBusy else { return }
                            focusedField = nil
                            withAnimation(.easeInOut(duration: 0.2)) {
                                isRegisterMode = false
                                appState.authErrorMessage = nil
                            }
                        } label: {
                            Text("Masuk Akun")
                                .font(.subheadline.bold())
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(!isRegisterMode ? EloraTheme.primary : Color.white)
                                .foregroundStyle(!isRegisterMode ? .white : EloraTheme.primary)
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(EloraTheme.cardBorder, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .disabled(isAuthBusy)
                        
                        Button {
                            guard !isAuthBusy else { return }
                            focusedField = nil
                            withAnimation(.easeInOut(duration: 0.2)) {
                                isRegisterMode = true
                                appState.authErrorMessage = nil
                            }
                        } label: {
                            Text("Daftar Baru")
                                .font(.subheadline.bold())
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(isRegisterMode ? EloraTheme.primary : Color.white)
                                .foregroundStyle(isRegisterMode ? .white : EloraTheme.primary)
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(EloraTheme.cardBorder, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .disabled(isAuthBusy)
                    }
                    
                    // Form Card
                    VStack(alignment: .leading, spacing: 18) {
                        if isRegisterMode {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Nama Lengkap Pendamping Keluarga")
                                    .font(.caption.bold())
                                    .foregroundStyle(.secondary)
                                TextField("Nama Lengkap", text: $fullName)
                                    .focused($focusedField, equals: .fullName)
                                    .autocorrectionDisabled()
                                    .submitLabel(.next)
                                    .onSubmit { focusedField = .email }
                                    .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
                                    .padding(13)
                                    .background(EloraTheme.primarySoft.opacity(0.5))
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }
                        
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Alamat Email")
                                .font(.caption.bold())
                                .foregroundStyle(.secondary)
                            TextField("email@elora.id", text: $email)
                                .focused($focusedField, equals: .email)
                                #if !os(watchOS)
                                .keyboardType(.emailAddress)
                                #endif
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .submitLabel(.next)
                                .onSubmit { focusedField = isRegisterMode ? .phone : .password }
                                .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
                                .padding(13)
                                .background(EloraTheme.primarySoft.opacity(0.5))
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        
                        if isRegisterMode {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Nomor Telepon / WhatsApp Darurat")
                                    .font(.caption.bold())
                                    .foregroundStyle(.secondary)
                                TextField("+62 812...", text: $phone)
                                    .focused($focusedField, equals: .phone)
                                    #if !os(watchOS)
                                    .keyboardType(.phonePad)
                                    #endif
                                    .autocorrectionDisabled()
                                    .submitLabel(.next)
                                    .onSubmit { focusedField = .password }
                                    .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
                                    .padding(13)
                                    .background(EloraTheme.primarySoft.opacity(0.5))
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }
                        
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Kata Sandi")
                                .font(.caption.bold())
                                .foregroundStyle(.secondary)
                            SecureField("Masukkan kata sandi", text: $password)
                                .focused($focusedField, equals: .password)
                                #if !os(watchOS)
                                .textContentType(.oneTimeCode)
                                #endif
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .submitLabel(isRegisterMode ? .next : .go)
                                .onSubmit {
                                    if isRegisterMode {
                                        focusedField = isJoiningExistingElderly ? .invitationCode : .elderlyName
                                    } else {
                                        submitAuthForm()
                                    }
                                }
                                .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
                                .padding(13)
                                .background(EloraTheme.primarySoft.opacity(0.5))
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        
                        if isRegisterMode {
                            Divider()
                                .padding(.vertical, 4)
                            
                            Label("Profil Lansia yang Didampingi", systemImage: "figure.walk")
                                .font(.subheadline.bold())
                                .foregroundStyle(EloraTheme.primary)
                            
                            Text("Pilih apakah ingin memasukkan data lansia baru atau sudah punya lansia di akun keluarga lalu masukkan kode undangan.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineSpacing(2)
                                .fixedSize(horizontal: false, vertical: true)
                            
                            // Two-Option Selector: Data Lansia Baru vs Sudah Punya Lansia (Kode Undangan)
                            HStack(spacing: 8) {
                                Button {
                                    focusedField = nil
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        isJoiningExistingElderly = false
                                        appState.authErrorMessage = nil
                                        if relationship == "Saudara Kandung" {
                                            relationship = "Anak Kandung"
                                        }
                                    }
                                } label: {
                                    VStack(spacing: 4) {
                                        Image(systemName: "person.badge.plus")
                                            .font(.subheadline.bold())
                                        Text("Data Lansia Baru")
                                            .font(.caption.bold())
                                            .multilineTextAlignment(.center)
                                        Text("Pendamping Utama")
                                            .font(.caption2)
                                            .opacity(0.85)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .padding(.horizontal, 8)
                                    .background(!isJoiningExistingElderly ? EloraTheme.primary : EloraTheme.primarySoft.opacity(0.55))
                                    .foregroundStyle(!isJoiningExistingElderly ? .white : EloraTheme.primary)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(!isJoiningExistingElderly ? EloraTheme.primary : EloraTheme.cardBorder, lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                                
                                Button {
                                    focusedField = nil
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        isJoiningExistingElderly = true
                                        appState.authErrorMessage = nil
                                        if relationship == "Anak Kandung" {
                                            relationship = "Saudara Kandung"
                                        }
                                    }
                                } label: {
                                    VStack(spacing: 4) {
                                        Image(systemName: "ticket.fill")
                                            .font(.subheadline.bold())
                                        Text("Sudah Punya Lansia")
                                            .font(.caption.bold())
                                            .multilineTextAlignment(.center)
                                        Text("Pakai Kode Undangan")
                                            .font(.caption2)
                                            .opacity(0.85)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .padding(.horizontal, 8)
                                    .background(isJoiningExistingElderly ? EloraTheme.primary : EloraTheme.primarySoft.opacity(0.55))
                                    .foregroundStyle(isJoiningExistingElderly ? .white : EloraTheme.primary)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(isJoiningExistingElderly ? EloraTheme.primary : EloraTheme.cardBorder, lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                            
                            if !isJoiningExistingElderly {
                                // Option 1: Enter New Elderly Name
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("Nama Lengkap Lansia")
                                        .font(.caption.bold())
                                        .foregroundStyle(.secondary)
                                    TextField("Masukkan nama lengkap lansia", text: $elderlyName)
                                        .focused($focusedField, equals: .elderlyName)
                                        .autocorrectionDisabled()
                                        .submitLabel(.next)
                                        .onSubmit { focusedField = .relationship }
                                        .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
                                        .padding(13)
                                        .background(EloraTheme.primarySoft.opacity(0.5))
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    
                                    Text("Setelah terdaftar, kode undangan keluarga acak akan tersedia di halaman Profil & Info Keluarga untuk dibagikan ke anggota keluarga lain.")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            } else {
                                // Option 2: Already Have Elderly -> Enter Family Invitation Code (Initially EMPTY, user inputs code shared from family info)
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Kode Undangan Keluarga")
                                        .font(.caption.bold())
                                        .foregroundStyle(.secondary)
                                    
                                    TextField("Masukkan kode undangan dari info keluarga", text: $invitationCode)
                                        .focused($focusedField, equals: .invitationCode)
                                        .textInputAutocapitalization(.characters)
                                        .autocorrectionDisabled()
                                        .font(.subheadline.monospaced().bold())
                                        .submitLabel(.next)
                                        .onSubmit { focusedField = .relationship }
                                        .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
                                        .padding(13)
                                        .background(EloraTheme.primarySoft.opacity(0.5))
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    
                                    HStack(alignment: .top, spacing: 8) {
                                        Image(systemName: "applewatch.radiowaves.left.and.right")
                                            .font(.caption.bold())
                                            .foregroundStyle(EloraTheme.primary)
                                            .padding(.top, 1)
                                        Text("Tidak perlu mengisi nama lansia lagi. Masukkan kode undangan acak yang dibagikan dari halaman Info Keluarga yang sudah memiliki lansia. Akun Anda akan otomatis terhubung ke lansia serta Apple Watch yang sama.")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .lineSpacing(2)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    .padding(10)
                                    .background(EloraTheme.primarySoft.opacity(0.6))
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                }
                            }
                            
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Hubungan Keluarga")
                                    .font(.caption.bold())
                                    .foregroundStyle(.secondary)
                                TextField(isJoiningExistingElderly ? "Misal: Saudara Kandung / Keponakan" : "Misal: Anak Kandung", text: $relationship)
                                    .focused($focusedField, equals: .relationship)
                                    .autocorrectionDisabled()
                                    .submitLabel(.go)
                                    .onSubmit { submitAuthForm() }
                                    .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
                                    .padding(13)
                                    .background(EloraTheme.primarySoft.opacity(0.5))
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }
                        
                        EloraInlineFormMessageView(message: appState.authErrorMessage, isError: true)
                        
                        Button {
                            submitAuthForm()
                        } label: {
                            HStack(spacing: 10) {
                                if isAuthBusy {
                                    ProgressView()
                                        .tint(.white)
                                }
                                Text(isAuthBusy
                                     ? (isRegisterMode ? "Mendaftarkan Akun..." : "Memverifikasi Akun...")
                                     : (isRegisterMode
                                        ? (isJoiningExistingElderly ? "Daftar & Gabung dengan Kode Undangan" : "Daftar & Hubungkan Lansia")
                                        : "Masuk Sekarang"))
                                    .font(.headline.bold())
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .padding(.horizontal, 12)
                            .background(isAuthBusy ? EloraTheme.primary.opacity(0.65) : EloraTheme.primary)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .disabled(isAuthBusy)
                        .padding(.top, 6)
                        
                        if isAuthBusy {
                            Button {
                                authTask?.cancel()
                                authTask = nil
                                appState.cancelActiveAuthentication()
                                isSubmitting = false
                            } label: {
                                Text("Batalkan Permintaan")
                                    .font(.caption.bold())
                                    .foregroundStyle(.secondary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .eloraCard()
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 20)
            }
            #if !os(watchOS)
            .scrollDismissesKeyboard(.interactively)
            #endif
        }
        .onDisappear {
            authTask?.cancel()
            authTask = nil
        }
        #if !os(watchOS)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Selesai") {
                    focusedField = nil
                }
                .font(.subheadline.bold())
                .foregroundStyle(EloraTheme.primary)
            }
        }
        #endif
    }
    
    private func submitAuthForm() {
        guard !isAuthBusy else { return }
        focusedField = nil
        isSubmitting = true
        authTask?.cancel()
        authTask = Task { @MainActor in
            defer {
                isSubmitting = false
                authTask = nil
            }
            if isRegisterMode {
                await appState.performRegister(
                    fullName: fullName,
                    email: email,
                    phone: phone,
                    password: password,
                    elderlyName: elderlyName,
                    relationship: relationship,
                    isJoiningExistingElderly: isJoiningExistingElderly,
                    invitationCode: invitationCode
                )
            } else {
                await appState.performLogin(email: email, password: password)
            }
        }
    }
}
