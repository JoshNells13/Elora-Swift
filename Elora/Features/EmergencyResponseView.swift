import SwiftUI

struct EmergencyResponseView: View {
    @Bindable var appState: EloraAppState
    @State private var selectedSection: EmergencyPageSection = .activeSOS
    @State private var resolvingEvent: EmergencyEvent?
    @State private var resolutionNoteText = ""
    @State private var resolveFormError: String? = nil
    @FocusState private var isResolveNoteFocused: Bool
    
    enum EmergencyPageSection: String, CaseIterable {
        case activeSOS = "Panggilan SOS & Darurat Aktif"
        case history = "Riwayat Penanganan"
    }
    
    /// Kejadian darurat yang masih aktif (`open`) dan membutuhkan tindakan segera
    private var activeEvents: [EmergencyEvent] {
        appState.emergencyEvents.filter { $0.state == .open }
    }
    
    /// Kejadian darurat yang sudah ditangani (`acknowledged`), selesai (`resolved`), atau dibatalkan
    private var handledAndResolvedHistoryEvents: [EmergencyEvent] {
        appState.emergencyEvents.filter { $0.state != .open }
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                EloraTheme.background.ignoresSafeArea()
                
                VStack(spacing: 0) {
                    sectionTabBar
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                    
                    ScrollView {
                        VStack(spacing: 22) {
                            if selectedSection == .activeSOS {
                                dualCaregiverWatchReadinessCard
                                quickEmergencyHeaderCard
                                
                                if activeEvents.isEmpty {
                                    emptyActiveSOSStateCard
                                } else {
                                    VStack(alignment: .leading, spacing: 14) {
                                        HStack {
                                            Label("Darurat Aktif Menunggu Respons (\(activeEvents.count))", systemImage: "bell.badge.fill")
                                                .font(.headline)
                                                .foregroundStyle(.red)
                                                .fixedSize(horizontal: false, vertical: true)
                                            Spacer()
                                        }
                                        
                                        ForEach(activeEvents) { event in
                                            eventCardContent(event, isHistoryTab: false)
                                        }
                                    }
                                }
                            } else {
                                historyHeaderSummaryCard
                                
                                if handledAndResolvedHistoryEvents.isEmpty {
                                    emptyHistoryStateCard
                                } else {
                                    ForEach(handledAndResolvedHistoryEvents) { event in
                                        eventCardContent(event, isHistoryTab: true)
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 14)
                    }
                    .refreshable {
                        await appState.triggerSkeletonRefresh()
                    }
                }
            }
            .navigationTitle("Pusat Darurat & SOS")
            .navigationBarTitleDisplayMode(.inline)
            .eloraPageHeaderLogo(subtitle: "Darurat")
            .sheet(item: $resolvingEvent) { event in
                resolveEventSheet(event)
            }
        }
    }
    
    // MARK: - Section Tab Bar (Pemisahan Halaman SOS Aktif vs Riwayat)
    
    private var sectionTabBar: some View {
        HStack(spacing: 10) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    selectedSection = .activeSOS
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "sos.circle.fill")
                        .font(.subheadline.bold())
                    Text("SOS & Darurat")
                        .font(.caption.bold())
                    if !activeEvents.isEmpty {
                        Text("\(activeEvents.count)")
                            .font(.caption2.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(selectedSection == .activeSOS ? Color.white : Color.red)
                            .foregroundStyle(selectedSection == .activeSOS ? Color.red : Color.white)
                            .clipShape(Capsule())
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(selectedSection == .activeSOS ? Color.red : Color.white)
                .foregroundStyle(selectedSection == .activeSOS ? .white : .red)
                .clipShape(Capsule())
                .overlay(
                    Capsule().stroke(Color.red.opacity(0.35), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    selectedSection = .history
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.subheadline.bold())
                    Text("Riwayat")
                        .font(.caption.bold())
                    if !handledAndResolvedHistoryEvents.isEmpty {
                        Text("\(handledAndResolvedHistoryEvents.count)")
                            .font(.caption2.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(selectedSection == .history ? Color.white : EloraTheme.primarySoft)
                            .foregroundStyle(EloraTheme.primary)
                            .clipShape(Capsule())
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(selectedSection == .history ? EloraTheme.primary : Color.white)
                .foregroundStyle(selectedSection == .history ? .white : EloraTheme.primary)
                .clipShape(Capsule())
                .overlay(
                    Capsule().stroke(EloraTheme.cardBorder, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
        }
    }
    
    // MARK: - SOS Active Header & Empty State
    
    private var quickEmergencyHeaderCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "sos.circle.fill")
                    .font(.largeTitle)
                    .foregroundStyle(Color.red)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Pemantauan Darurat & SOS")
                        .font(.headline)
                    Text("Sinyal SOS, kesehatan, dan jatuh dari Apple Watch lansia beserta kontak eskalasi darurat.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(appState.isWatchPaired ? Color.green : Color.orange)
                        .frame(width: 8, height: 8)
                    Text(appState.isWatchPaired ? "Sensor Jatuh & SOS Jam Aktif" : "Menunggu Koneksi Apple Watch")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Text("RS: \((appState.medicalID.preferredHospital.isEmpty || appState.medicalID.preferredHospital == "-") ? "Belum diisi" : appState.medicalID.preferredHospital)")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(EloraTheme.primary)
                    .lineLimit(1)
            }
            .padding(12)
            .background(EloraTheme.primarySoft)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            
            if !appState.activeEmergencyEvents.isEmpty || appState.isSOSAlarmRinging {
                Button {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        appState.turnOffActiveEmergency(by: "Keluarga (Pusat Darurat HP)")
                    }
                } label: {
                    Label("Matikan Semua SOS & Butuh Bantuan (Kondisi Aman)", systemImage: "phone.down.circle.fill")
                        .font(.caption.bold())
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .padding(.horizontal, 10)
                        .background(Color.red)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            
            // Pemicu Langsung & Sensor Gerakan Tangan Lansia
            VStack(alignment: .leading, spacing: 10) {
                Text("Pemicu Darurat & Sensor Gerakan Tangan Lansia")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                
                HStack(spacing: 10) {
                    Button {
                        Task {
                            await appState.triggerHandGestureSensor(.wristShakeSOS)
                        }
                    } label: {
                        Label("Sensor Gerak SOS", systemImage: "hand.raised.brakesignal")
                            .font(.caption.bold())
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .padding(.horizontal, 8)
                            .background(Color.red.opacity(0.12))
                            .foregroundStyle(.red)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    
                    Button {
                        Task {
                            await appState.triggerHandGestureSensor(.doubleClenchAssist)
                        }
                    } label: {
                        Label("Sensor Butuh Bantuan", systemImage: "hand.tap.fill")
                            .font(.caption.bold())
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .padding(.horizontal, 8)
                            .background(EloraTheme.primarySoft)
                            .foregroundStyle(EloraTheme.primary)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .eloraCard()
    }
    
    // MARK: - Dual-Caregiver Watch Readiness & Escalation Card (Read-Only Info, No Account Swap)
    
    private var dualCaregiverWatchReadinessCard: some View {
        let u1Name = appState.user1Name.isEmpty ? "Budi Santoso" : appState.user1Name
        let u2Name = appState.user2Name
        let watchStatusText = appState.isWatchPaired ? "Watch Aktif" : "Watch Terputus"
        
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Siaga Pendamping Keluarga", systemImage: "person.2.wave.2.fill")
                    .font(.subheadline.bold())
                    .foregroundStyle(EloraTheme.primary)
                Spacer()
                HStack(spacing: 4) {
                    Image(systemName: appState.isWatchPaired ? "applewatch.radiowaves.left.and.right" : "applewatch.slash")
                    Text(appState.isWatchPaired ? "Tersambung" : "Belum Tersambung")
                }
                .font(.caption2.bold())
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background((appState.isWatchPaired ? Color.green : Color.orange).opacity(0.14))
                .foregroundStyle(appState.isWatchPaired ? .green : .orange)
                .clipShape(Capsule())
            }
            
            Text(
                appState.hasConnectedSecondCaregiver
                ? "Jika pendamping utama tidak merespons, panggilan darurat otomatis dialihkan ke pendamping keluarga."
                : "Belum ada pendamping keluarga lain yang terhubung. Bagikan kode undangan keluarga di menu Profil untuk menambahkan pendamping siaga."
            )
                .font(.caption)
                .foregroundStyle(.secondary)
            
            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "person.crop.circle.fill")
                        .font(.subheadline.bold())
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Urutan #1 • Utama")
                            .font(.caption.bold())
                        Text("\(u1Name) • \(watchStatusText)")
                            .font(.caption2)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .padding(10)
                .frame(maxWidth: .infinity)
                .background(EloraTheme.primarySoft.opacity(0.65))
                .foregroundStyle(EloraTheme.primary)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                
                if appState.hasConnectedSecondCaregiver {
                    HStack(spacing: 8) {
                        Image(systemName: "person.crop.circle.badge.checkmark")
                            .font(.subheadline.bold())
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Urutan #2 • Siaga")
                                .font(.caption.bold())
                            Text("\(u2Name) • \(watchStatusText)")
                                .font(.caption2)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity)
                    .background(EloraTheme.primarySoft.opacity(0.65))
                    .foregroundStyle(EloraTheme.primary)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                } else {
                    HStack(spacing: 8) {
                        Image(systemName: "person.badge.plus")
                            .font(.subheadline.bold())
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Urutan #2 • Kosong")
                                .font(.caption.bold())
                            Text("Belum ada keluarga")
                                .font(.caption2)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity)
                    .background(Color.secondary.opacity(0.1))
                    .foregroundStyle(.secondary)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
        .eloraCard()
    }
    
    private var emptyActiveSOSStateCard: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.shield.fill")
                .font(.system(size: 44))
                .foregroundStyle(.green)
            Text("Tidak Ada Panggilan SOS Aktif")
                .font(.headline)
            Text("Kondisi \(appState.currentElderly?.fullName ?? "Lansia") terpantau aman. Seluruh kejadian yang sudah ditangani dapat dilihat pada tab Riwayat.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            
            if !handledAndResolvedHistoryEvents.isEmpty {
                Button {
                    withAnimation {
                        selectedSection = .history
                    }
                } label: {
                    Label("Lihat \(handledAndResolvedHistoryEvents.count) Riwayat Penanganan", systemImage: "clock.arrow.circlepath")
                        .font(.caption.bold())
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(EloraTheme.primarySoft)
                        .foregroundStyle(EloraTheme.primary)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .eloraCard()
    }
    
    // MARK: - History Header & Empty State
    
    private var historyHeaderSummaryCard: some View {
        HStack(spacing: 14) {
            Image(systemName: "clock.badge.checkmark.fill")
                .font(.title)
                .foregroundStyle(EloraTheme.primary)
                .frame(width: 48, height: 48)
                .background(EloraTheme.primarySoft)
                .clipShape(Circle())
            
            VStack(alignment: .leading, spacing: 4) {
                Text("Riwayat SOS & Penanganan Darurat")
                    .font(.headline)
                Text("Daftar kejadian darurat yang sedang ditangani maupun yang telah diselesaikan oleh keluarga.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
        }
        .eloraCard()
    }
    
    private var emptyHistoryStateCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "tray.fill")
                .font(.system(size: 36))
                .foregroundStyle(.secondary)
            Text("Belum Ada Riwayat Penanganan")
                .font(.headline)
            Text("Kejadian SOS atau darurat yang sudah Anda tangani akan otomatis tersimpan di halaman Riwayat ini.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .eloraCard()
    }
    
    // MARK: - Event Card
    
    @ViewBuilder
    private func eventCardContent(_ event: EmergencyEvent, isHistoryTab: Bool) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(event.level.shortBadge)
                    .font(.caption2.bold())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(levelColor(event.level).opacity(0.14))
                    .foregroundStyle(levelColor(event.level))
                    .clipShape(Capsule())
                
                Text(event.eventType.displayName)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                
                Spacer()
                EmergencyStateBadge(state: event.state)
            }
            
            VStack(alignment: .leading, spacing: 6) {
                Text(event.triggerTitle)
                    .font(.title3.bold())
                    .fixedSize(horizontal: false, vertical: true)
                Text(event.triggerReason)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Waktu Kejadian: \(event.createdAt.formatted(date: .abbreviated, time: .shortened)) • Sumber: \(event.triggeredFrom)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            
            if let loc = event.lastKnownLocation {
                HStack(spacing: 8) {
                    Image(systemName: "location.fill")
                        .foregroundStyle(EloraTheme.primary)
                    Text(loc.addressName)
                        .font(.caption.weight(.medium))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(EloraTheme.primarySoft)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            
            Divider()
            
            VStack(alignment: .leading, spacing: 10) {
                Text("Urutan Kontak Respons Keluarga")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                
                ForEach(event.escalationChain) { step in
                    HStack(spacing: 10) {
                        Image(systemName: step.isCurrentTier ? "bell.circle.fill" : (step.notifiedAt != nil ? "checkmark.circle.fill" : "circle"))
                            .foregroundStyle(step.isCurrentTier ? EloraTheme.primary : (step.notifiedAt != nil ? .green : .secondary))
                        
                        Text(step.contactName)
                            .font(.subheadline.weight(step.isCurrentTier ? .semibold : .regular))
                            .fixedSize(horizontal: false, vertical: true)
                        
                        Spacer()
                        
                        if step.isCurrentTier && event.state == .open {
                            Button("Hubungi Berikutnya") {
                                appState.escalateToNextTier(eventId: event.id)
                            }
                            .font(.caption2.bold())
                            .foregroundStyle(EloraTheme.primary)
                        }
                    }
                }
            }
            
            if let ackBy = event.acknowledgedBy, let ackAt = event.acknowledgedAt {
                HStack(spacing: 8) {
                    Image(systemName: "hand.raised.fill")
                        .foregroundStyle(EloraTheme.primary)
                    Text("Ditangani oleh \(ackBy) • \(ackAt.formatted(date: .omitted, time: .shortened))")
                        .font(.caption.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(EloraTheme.primarySoft)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            
            if event.state == .resolved {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundStyle(.green)
                        Text("Diselesaikan oleh \(event.resolvedBy ?? "-")")
                            .font(.caption.bold())
                    }
                    if let notes = event.resolutionNotes, !notes.isEmpty {
                        Text("\"\(notes)\"")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.green.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            
            if event.state != .resolved {
                let u1Name = appState.user1Name.isEmpty ? "Pendamping Utama" : appState.user1Name
                let u2Name = appState.hasConnectedSecondCaregiver ? appState.user2Name : "Kontak Cadangan"
                
                VStack(spacing: 10) {
                    if event.state == .open {
                        if event.currentEscalationIndex == 0 {
                            Button {
                                withAnimation(.easeInOut(duration: 0.25)) {
                                    appState.escalateToNextTier(eventId: event.id)
                                }
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "person.2.wave.2.fill")
                                        .font(.caption.bold())
                                    Text("\(u1Name) Tidak Bisa / Tidak Merespons → Alihkan ke \(u2Name)")
                                        .font(.caption.bold())
                                        .multilineTextAlignment(.center)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .padding(.horizontal, 10)
                                .background(Color.orange.opacity(0.16))
                                .foregroundStyle(Color.orange)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .stroke(Color.orange.opacity(0.45), lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                        } else if event.currentEscalationIndex == 1 && appState.hasConnectedSecondCaregiver {
                            HStack(spacing: 8) {
                                Image(systemName: "bell.and.waves.left.and.right.fill")
                                    .foregroundStyle(.orange)
                                Text("\(u1Name) tidak merespons. Kini \(u2Name) (Pendamping Keluarga) Siap Menangani!")
                                    .font(.caption.bold())
                                    .foregroundStyle(.primary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.orange.opacity(0.14))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }
                    
                    HStack(spacing: 10) {
                        if event.state == .open {
                            Button {
                                withAnimation(.easeInOut(duration: 0.25)) {
                                    appState.acknowledgeEvent(
                                        eventId: event.id,
                                        asUser2: event.currentEscalationIndex == 1 || appState.activeCaregiverSlot == 2
                                    )
                                    selectedSection = .history
                                }
                            } label: {
                                Label(
                                    event.currentEscalationIndex == 1 || appState.activeCaregiverSlot == 2
                                        ? "Tangani oleh \(u2Name)"
                                        : "Tangani oleh \(u1Name)",
                                    systemImage: "hand.raised.fill"
                                )
                                    .font(.caption.bold())
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(EloraTheme.primary)
                        }
                        
                        Button {
                            resolutionNoteText = ""
                            resolveFormError = nil
                            resolvingEvent = event
                        } label: {
                            Label("Selesaikan", systemImage: "checkmark.circle.fill")
                                .font(.caption.bold())
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.green)
                    }
                    
                    Button {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            let responderLabel = appState.activeCaregiverSlot == 2 ? u2Name : u1Name
                            appState.turnOffActiveEmergency(by: "Keluarga (\(responderLabel))")
                        }
                    } label: {
                        Label("Matikan SOS & Butuh Bantuan Sekarang (Lansia Aman)", systemImage: "phone.down.fill")
                            .font(.caption.bold())
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .padding(.horizontal, 10)
                            .background(Color.red.opacity(0.12))
                            .foregroundStyle(.red)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .eloraCard()
    }
    
    private func levelColor(_ level: EmergencyLevel) -> Color {
        switch level {
        case .level1HealthCheck: return EloraTheme.primary
        case .level2UrgentAssistance: return .orange
        case .level3EmergencySOS: return .red
        }
    }
    
    private func resolveEventSheet(_ event: EmergencyEvent) -> some View {
        NavigationStack {
            Form {
                if let error = resolveFormError {
                    Section {
                        EloraInlineFormMessageView(message: error, isError: true)
                    }
                }
                
                Section("Kejadian Darurat") {
                    LabeledContent("Judul", value: event.triggerTitle)
                    LabeledContent("Ditangani Oleh", value: event.acknowledgedBy ?? appState.currentUser.fullName)
                }
                
                Section("Catatan Penyelesaian") {
                    TextField("Contoh: Lansia sudah dihubungi dan kondisi aman di rumah.", text: $resolutionNoteText, axis: .vertical)
                        .focused($isResolveNoteFocused)
                        .lineLimit(3...5)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .eloraKeyboardDismissToolbar()
            .navigationTitle("Selesaikan Kejadian")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") {
                        resolveFormError = nil
                        isResolveNoteFocused = false
                        resolvingEvent = nil
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Selesai") {
                        let trimmedNote = resolutionNoteText.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard trimmedNote.count >= 3 else {
                            resolveFormError = "Mohon tuliskan catatan singkat kondisi lansia minimal 3 karakter sebelum menyelesaikan kejadian."
                            appState.showFeedback(
                                type: .error,
                                title: "Catatan Belum Diisi",
                                message: "Tuliskan catatan penanganan singkat agar riwayat keluarga tetap tercatat jelas."
                            )
                            return
                        }
                        resolveFormError = nil
                        isResolveNoteFocused = false
                        appState.resolveEvent(eventId: event.id, notes: trimmedNote)
                        resolvingEvent = nil
                        withAnimation {
                            selectedSection = .history
                        }
                    }
                    .bold()
                }
            }
        }
    }
}
