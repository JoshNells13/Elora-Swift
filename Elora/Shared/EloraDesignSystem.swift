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
        #if canImport(UIKit)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #endif
    }
    
    func eloraKeyboardDismissToolbar() -> some View {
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
                        Text(appState.isSOSAlarmRinging ? "DERING DARURAT AKTIF (NOTIFIKASI 1X)" : "STATUS DARURAT / BUTUH BANTUAN AKTIF")
                            .font(.caption2.weight(.black))
                            .foregroundStyle(.white.opacity(0.95))
                            .fixedSize(horizontal: false, vertical: true)
                        
                        Text(appState.activeAlarmTitle.isEmpty ? (appState.activeEmergencyEvents.first?.triggerTitle ?? "Peringatan Darurat Lansia") : appState.activeAlarmTitle)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                        
                        Text(appState.activeAlarmSubtitle.isEmpty ? (appState.activeEmergencyEvents.first?.triggerReason ?? "Keluarga atau lansia dapat mematikan peringatan ini jika kondisi sudah aman.") : appState.activeAlarmSubtitle)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.92))
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                
                VStack(spacing: 8) {
                    Button {
                        appState.turnOffActiveEmergency(by: "Keluarga (\(appState.currentUser.fullName.isEmpty ? "Pendamping" : appState.currentUser.fullName))")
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
    
    private enum AuthField: Hashable {
        case fullName
        case email
        case phone
        case password
        case elderlyName
        case relationship
    }
    
    @FocusState private var focusedField: AuthField?
    
    // Form Inputs (Connected to Live Backend Account)
    @State private var fullName: String = ""
    @State private var email: String = "caregiver@elora.health"
    @State private var phone: String = ""
    @State private var password: String = "password123"
    @State private var elderlyName: String = "Opa Sudirman"
    @State private var relationship: String = "Anak Kandung"
    @State private var isSubmitting: Bool = false
    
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
                        
                        Button {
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
                                    .textContentType(.name)
                                    .submitLabel(.next)
                                    .onSubmit { focusedField = .email }
                                    .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
                                    .padding(13)
                                    .background(EloraTheme.primarySoft.opacity(0.5))
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .contentShape(Rectangle())
                                    .onTapGesture { focusedField = .fullName }
                            }
                        }
                        
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Alamat Email")
                                .font(.caption.bold())
                                .foregroundStyle(.secondary)
                            TextField("email@elora.id", text: $email)
                                .focused($focusedField, equals: .email)
                                .keyboardType(.emailAddress)
                                .textContentType(.emailAddress)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .submitLabel(.next)
                                .onSubmit { focusedField = isRegisterMode ? .phone : .password }
                                .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
                                .padding(13)
                                .background(EloraTheme.primarySoft.opacity(0.5))
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .contentShape(Rectangle())
                                .onTapGesture { focusedField = .email }
                        }
                        
                        if isRegisterMode {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Nomor Telepon / WhatsApp Darurat")
                                    .font(.caption.bold())
                                    .foregroundStyle(.secondary)
                                TextField("+62 812...", text: $phone)
                                    .focused($focusedField, equals: .phone)
                                    .keyboardType(.phonePad)
                                    .textContentType(.telephoneNumber)
                                    .submitLabel(.next)
                                    .onSubmit { focusedField = .password }
                                    .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
                                    .padding(13)
                                    .background(EloraTheme.primarySoft.opacity(0.5))
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .contentShape(Rectangle())
                                    .onTapGesture { focusedField = .phone }
                            }
                        }
                        
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Kata Sandi")
                                .font(.caption.bold())
                                .foregroundStyle(.secondary)
                            SecureField("Masukkan kata sandi", text: $password)
                                .focused($focusedField, equals: .password)
                                .textContentType(isRegisterMode ? .newPassword : .password)
                                .submitLabel(isRegisterMode ? .next : .go)
                                .onSubmit {
                                    if isRegisterMode {
                                        focusedField = .elderlyName
                                    } else {
                                        submitAuthForm()
                                    }
                                }
                                .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
                                .padding(13)
                                .background(EloraTheme.primarySoft.opacity(0.5))
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .contentShape(Rectangle())
                                .onTapGesture { focusedField = .password }
                        }
                        
                        if isRegisterMode {
                            Divider()
                                .padding(.vertical, 4)
                            
                            Label("Profil Lansia yang Didampingi", systemImage: "figure.walk")
                                .font(.subheadline.bold())
                                .foregroundStyle(EloraTheme.primary)
                            
                            Text("Cukup isi nama lengkap lansia terlebih dahulu. Data profil lainnya akan dikosongkan dan dapat dilengkapi nanti.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineSpacing(2)
                                .fixedSize(horizontal: false, vertical: true)
                            
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Nama Lengkap Lansia")
                                    .font(.caption.bold())
                                    .foregroundStyle(.secondary)
                                TextField("Masukkan nama lengkap lansia", text: $elderlyName)
                                    .focused($focusedField, equals: .elderlyName)
                                    .submitLabel(.next)
                                    .onSubmit { focusedField = .relationship }
                                    .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
                                    .padding(13)
                                    .background(EloraTheme.primarySoft.opacity(0.5))
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .contentShape(Rectangle())
                                    .onTapGesture { focusedField = .elderlyName }
                            }
                            
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Hubungan Keluarga")
                                    .font(.caption.bold())
                                    .foregroundStyle(.secondary)
                                TextField("Misal: Anak Kandung", text: $relationship)
                                    .focused($focusedField, equals: .relationship)
                                    .submitLabel(.go)
                                    .onSubmit { submitAuthForm() }
                                    .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
                                    .padding(13)
                                    .background(EloraTheme.primarySoft.opacity(0.5))
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .contentShape(Rectangle())
                                    .onTapGesture { focusedField = .relationship }
                            }
                        }
                        
                        EloraInlineFormMessageView(message: appState.authErrorMessage, isError: true)
                        
                        Button {
                            submitAuthForm()
                        } label: {
                            HStack(spacing: 10) {
                                if isSubmitting {
                                    ProgressView()
                                        .tint(.white)
                                }
                                Text(isRegisterMode ? "Daftar & Hubungkan Lansia" : "Masuk Sekarang")
                                    .font(.headline.bold())
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(EloraTheme.primary)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 6)
                    }
                    .eloraCard()
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 20)
            }
            .scrollDismissesKeyboard(.interactively)
        }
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
    }
    
    private func submitAuthForm() {
        focusedField = nil
        guard !isSubmitting else { return }
        isSubmitting = true
        Task {
            if isRegisterMode {
                await appState.performRegister(
                    fullName: fullName,
                    email: email,
                    phone: phone,
                    password: password,
                    elderlyName: elderlyName,
                    relationship: relationship
                )
            } else {
                await appState.performLogin(email: email, password: password)
            }
            isSubmitting = false
        }
    }
}
