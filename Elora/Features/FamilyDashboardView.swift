import SwiftUI

struct FamilyDashboardView: View {
    @Bindable var appState: EloraAppState
    @Binding var selectedTab: Int
    @State private var showingNotifications = false
    @State private var selectedHealthDetail: HealthSample?
    @State private var showingDeviceDetail = false
    @State private var showingSimulationSheet = false
    
    var unreadNotificationsCount: Int {
        appState.notifications.filter { !$0.isRead }.count
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                EloraTheme.background.ignoresSafeArea()
                
                if appState.isSkeletonLoading {
                    ScrollView {
                        EloraSkeletonDashboardView()
                            .padding(.horizontal, 20)
                            .padding(.vertical, 16)
                    }
                } else if !appState.currentUser.hasActiveRelation {
                    noCaregiverRelationView
                } else if let elderly = appState.currentElderly {
                    ScrollView {
                        VStack(spacing: 22) {
                            if let banner = appState.statusBannerMessage {
                                statusBanner(banner)
                            }
                            
                            elderlyHeaderCard(elderly)
                            
                            if !appState.emergencyEvents.filter({ $0.state == .open }).isEmpty {
                                activeEmergencyBanner
                            }
                            
                            oneTapDailyAssistanceSection
                            
                            latestLocationSummaryCard
                            
                            healthSummarySection
                            
                            nextMedicationSummaryCard
                            
                            nextMealSummaryCard
                            
                            deviceStatusSummaryCard
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 16)
                    }
                    .refreshable {
                        await appState.triggerSkeletonRefresh()
                    }
                }
            }
            .navigationTitle("Beranda Keluarga")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    EloraBrandLogoBar(subtitle: "Keluarga")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingNotifications = true
                    } label: {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: "bell.fill")
                                .font(.title3)
                                .foregroundStyle(EloraTheme.primary)
                            if unreadNotificationsCount > 0 {
                                Text("\(unreadNotificationsCount)")
                                    .font(.caption2.bold())
                                    .foregroundStyle(.white)
                                    .padding(4)
                                    .background(Color.red)
                                    .clipShape(Circle())
                                    .offset(x: 6, y: -6)
                            }
                        }
                    }
                }
            }
            .sheet(isPresented: $showingNotifications) {
                NotificationCenterSheet(appState: appState)
            }
            .sheet(item: $selectedHealthDetail) { sample in
                HealthSampleDetailSheet(sample: sample)
            }
            .sheet(isPresented: $showingDeviceDetail) {
                DeviceStatusDetailSheet(appState: appState)
            }

        }
    }
    
    // MARK: - Subviews
    
    private var noCaregiverRelationView: some View {
        ContentUnavailableView {
            Label("Profil Lansia Belum Terhubung", systemImage: "person.badge.shield.checkmark.fill")
                .foregroundStyle(EloraTheme.primary)
        } description: {
            Text("Hubungkan akun Anda dengan kode undangan keluarga untuk mulai memantau kondisi dan keselamatan lansia.")
        } actions: {
            Button("Hubungkan Profil Lansia") {
                selectedTab = 4
            }
            .buttonStyle(.borderedProminent)
            .tint(EloraTheme.primary)
        }
        .padding(24)
    }
    
    private func statusBanner(_ message: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundStyle(EloraTheme.primary)
            Text(message)
                .font(.caption)
                .foregroundStyle(.primary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            Button {
                appState.statusBannerMessage = nil
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .background(EloraTheme.primarySoft)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
    
    private func elderlyHeaderCard(_ elderly: ElderlyProfile) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(EloraTheme.primary.gradient)
                        .frame(width: 64, height: 64)
                    Image(systemName: elderly.avatarSymbol)
                        .font(.system(size: 30))
                        .foregroundStyle(.white)
                }
                
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(elderly.fullName)
                            .font(.title3.bold())
                            .fixedSize(horizontal: false, vertical: true)
                        if elderly.age > 0 && !appState.keepElderlyProfileFieldsEmptyUntilEdited {
                            Text("\(elderly.age) thn")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    
                    let relationText = elderly.relationship.isEmpty ? "Profil Lansia" : elderly.relationship
                    Text("\(relationText) • \(appState.currentUser.role.rawValue)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
            }
            
            Divider()
            
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(appState.isWatchPaired ? (appState.deviceStatus.connectionState == .online ? Color.green : Color.orange) : Color.red)
                        .frame(width: 8, height: 8)
                    Text(appState.isWatchPaired ? (appState.deviceStatus.connectionState == .online ? "Apple Watch Terhubung (Sensor Aktif)" : "Apple Watch Terputus") : "Apple Watch Belum Tersambung")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                
                Spacer()
                
                if !appState.isWatchPaired {
                    Button("Sambungkan Jam") {
                        showingDeviceDetail = true
                    }
                    .font(.caption.bold())
                    .foregroundStyle(EloraTheme.primary)
                } else if let lastSync = appState.deviceStatus.lastSyncTime {
                    Text("Aktif \(lastSync.formatted(date: .omitted, time: .standard))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .eloraCard()
    }
    
    private var activeEmergencyBanner: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(appState.emergencyEvents.filter { $0.state == .open }) { event in
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Label(event.level.shortBadge, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption.bold())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.red)
                            .clipShape(Capsule())
                        
                        Spacer()
                        EmergencyStateBadge(state: event.state)
                    }
                    
                    VStack(alignment: .leading, spacing: 6) {
                        Text(event.triggerTitle)
                            .font(.headline)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(event.triggerReason)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    
                    VStack(spacing: 10) {
                        HStack(spacing: 12) {
                            if event.state == .open {
                                Button {
                                    appState.acknowledgeEvent(eventId: event.id)
                                } label: {
                                    Text("Tangani Sekarang")
                                        .font(.subheadline.bold())
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 6)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(EloraTheme.primary)
                            }
                            
                            Button {
                                selectedTab = 2
                            } label: {
                                Text("Detail Darurat")
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                            }
                            .buttonStyle(.bordered)
                            .tint(EloraTheme.primary)
                        }
                        
                        Button {
                            withAnimation(.easeInOut(duration: 0.25)) {
                                appState.turnOffActiveEmergency(by: "Keluarga (Beranda HP)")
                            }
                        } label: {
                            Label("Matikan SOS & Butuh Bantuan (Kondisi Aman)", systemImage: "phone.down.fill")
                                .font(.caption.bold())
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .padding(.horizontal, 10)
                                .background(Color.red)
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(20)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(Color.red.opacity(0.35), lineWidth: 1.5)
                )
            }
        }
    }
    
    private var oneTapDailyAssistanceSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Tindakan Cepat Keluarga")
                .font(.headline)
            
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                Button {
                    Task {
                        await appState.triggerEmergencyEvent(
                            level: .level3EmergencySOS,
                            title: "Panggilan Darurat SOS",
                            reason: "Permintaan darurat SOS dikirim ke seluruh kontak eskalasi keluarga.",
                            source: "ELORA Keluarga"
                        )
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        Image(systemName: "sos.circle.fill")
                            .font(.title2)
                        Text("SOS Darurat")
                            .font(.subheadline.bold())
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .frame(maxWidth: .infinity, minHeight: 78, maxHeight: 78, alignment: .leading)
                    .padding(16)
                    .background(Color.red)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                
                Button {
                    Task {
                        await appState.triggerEmergencyEvent(
                            level: .level2UrgentAssistance,
                            title: "Permintaan Butuh Bantuan",
                            reason: "Pemberitahuan bantuan segera dikirim ke keluarga.",
                            source: "ELORA Keluarga"
                        )
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        Image(systemName: "bell.and.waves.left.and.right.fill")
                            .font(.title2)
                        Text("Butuh Bantuan")
                            .font(.subheadline.bold())
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .frame(maxWidth: .infinity, minHeight: 78, maxHeight: 78, alignment: .leading)
                    .padding(16)
                    .background(EloraTheme.primary)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                
                Button {
                    Task {
                        await appState.triggerEmergencyEvent(
                            level: .level1HealthCheck,
                            title: "Tanya Kondisi Lansia",
                            reason: "Mengirim pengingat pemeriksaan kondisi ke Apple Watch \(appState.currentElderly?.fullName ?? "Lansia").",
                            source: "ELORA Keluarga"
                        )
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        Image(systemName: "heart.text.square.fill")
                            .font(.title2)
                            .foregroundStyle(EloraTheme.primary)
                        Text("Cek Kondisi")
                            .font(.subheadline.bold())
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .frame(maxWidth: .infinity, minHeight: 78, maxHeight: 78, alignment: .leading)
                    .padding(16)
                    .background(EloraTheme.primarySoft)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                
                Button {
                    showingSimulationSheet = true
                } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        Image(systemName: "slider.horizontal.below.square.and.square.filled")
                            .font(.title2)
                            .foregroundStyle(EloraTheme.primary)
                        Text("Pengaturan")
                            .font(.subheadline.bold())
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .frame(maxWidth: .infinity, minHeight: 78, maxHeight: 78, alignment: .leading)
                    .padding(16)
                    .background(EloraTheme.primarySoft)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
            }
            
            if !appState.activeEmergencyEvents.isEmpty || appState.isSOSAlarmRinging {
                Button {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        appState.turnOffActiveEmergency(by: "Keluarga (Beranda HP)")
                    }
                } label: {
                    Label("Matikan SOS & Butuh Bantuan (Hentikan Suara Dering)", systemImage: "phone.down.circle.fill")
                        .font(.subheadline.bold())
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .padding(.horizontal, 12)
                        .background(Color.red.opacity(0.14))
                        .foregroundStyle(.red)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .eloraCard()
    }
    
    private var latestLocationSummaryCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Lokasi Terkini", systemImage: "location.fill")
                    .font(.headline)
                    .foregroundStyle(EloraTheme.primary)
                Spacer()
                if let loc = appState.latestLocation {
                    FreshnessBadge(freshness: loc.freshness)
                } else {
                    FreshnessBadge(freshness: .unavailable)
                }
            }
            
            if appState.isWatchPaired, let loc = appState.latestLocation {
                Text(loc.addressName)
                    .font(.body.weight(.medium))
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                
                HStack {
                    Text(loc.statusLabel)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("Diperbarui \(loc.timestamp.formatted(date: .omitted, time: .shortened))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else {
                Text(
                    appState.isWatchPaired
                    ? "Lokasi belum tersedia. Pastikan izin lokasi aktif."
                    : "Belum ada data lokasi karena Apple Watch belum terhubung."
                )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            
            Button {
                selectedTab = 1
            } label: {
                HStack {
                    Text("Lihat Peta & Zona Aman")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.bold())
                }
                .foregroundStyle(EloraTheme.primary)
                .padding(.top, 4)
            }
        }
        .eloraCard()
    }
    
    private var healthSummarySection: some View {
        let prioritizedSamples: [HealthSample] = {
            let coreMetrics: [HealthMetricType] = [.heartRate, .spO2, .fallDetection, .stressLevel, .sleep, .steps]
            var result: [HealthSample] = []
            for m in coreMetrics {
                if let sample = appState.healthSamples.first(where: { $0.metric == m }) {
                    result.append(sample)
                }
            }
            if result.isEmpty {
                return Array(appState.healthSamples.prefix(6))
            }
            return result
        }()
        
        return VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                Label("Kondisi Kesehatan", systemImage: "heart.fill")
                    .font(.headline)
                    .foregroundStyle(EloraTheme.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                
                if appState.isWatchPaired {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 6, height: 6)
                        Text("JAM AKTIF")
                            .font(.system(size: 9, weight: .black, design: .rounded))
                            .foregroundStyle(.green)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.green.opacity(0.12))
                    .clipShape(Capsule())
                    .fixedSize(horizontal: true, vertical: false)
                }
                
                Spacer(minLength: 4)
                Button("Selengkapnya") {
                    selectedTab = 3
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(EloraTheme.primary)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
            }
            
            if !appState.isWatchPaired || prioritizedSamples.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "applewatch.slash")
                        .font(.system(size: 32))
                        .foregroundStyle(EloraTheme.primary)
                    Text("Data Kesehatan Belum Tersedia")
                        .font(.subheadline.bold())
                    Text("Apple Watch belum terhubung atau koneksi telah diputuskan. Sambungkan kode dari layar Apple Watch untuk menampilkan sensor kesehatan lansia.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity)
                .background(EloraTheme.primarySoft.opacity(0.45))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                    ForEach(prioritizedSamples) { sample in
                        Button {
                            selectedHealthDetail = sample
                        } label: {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Image(systemName: sample.metric.icon)
                                        .foregroundStyle(sample.isAnomaly ? .red : EloraTheme.primary)
                                    Spacer()
                                    if sample.isAnomaly {
                                        Circle()
                                            .fill(Color.red)
                                            .frame(width: 8, height: 8)
                                    } else if appState.isWatchPaired {
                                        Circle()
                                            .fill(Color.green.opacity(0.75))
                                            .frame(width: 6, height: 6)
                                    }
                                }
                                
                                HStack(alignment: .firstTextBaseline, spacing: 4) {
                                    Text(sample.formattedValue)
                                        .font(.title3.bold())
                                        .foregroundStyle(sample.isAnomaly ? .red : .primary)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.68)
                                        .contentTransition(.numericText())
                                    if sample.numericValue != nil && sample.metric != .fallDetection && sample.metric != .stressLevel {
                                        Text(sample.metric.unit)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.75)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                
                                Text(sample.metric.rawValue)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.78)
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, minHeight: 106, maxHeight: 106, alignment: .leading)
                            .background(sample.isAnomaly ? Color.red.opacity(0.1) : EloraTheme.primarySoft.opacity(0.6))
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .eloraCard()
    }
    
    private var nextMedicationSummaryCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Jadwal Obat Hari Ini", systemImage: "pills.fill")
                    .font(.headline)
                    .foregroundStyle(EloraTheme.primary)
                Spacer()
                Button("Kelola") {
                    selectedTab = 3
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(EloraTheme.primary)
            }
            
            ForEach(appState.medications) { med in
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(med.medicineName)
                            .font(.subheadline.weight(.semibold))
                        Text("\(med.dosage) • \(med.timeString)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(med.status.rawValue)
                        .font(.caption2.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(medStatusColor(med.status).opacity(0.12))
                        .foregroundStyle(medStatusColor(med.status))
                        .clipShape(Capsule())
                }
                .padding(.vertical, 4)
            }
        }
        .eloraCard()
    }
    
    private var nextMealSummaryCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Jadwal Makan Hari Ini", systemImage: "fork.knife.circle.fill")
                    .font(.headline)
                    .foregroundStyle(EloraTheme.primary)
                Spacer()
                Button("Kelola") {
                    selectedTab = 3
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(EloraTheme.primary)
            }
            
            ForEach(appState.mealSchedules) { meal in
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(meal.mealName)
                            .font(.subheadline.weight(.semibold))
                        Text("\(meal.menuRecommendation) • \(meal.timeString)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    Text(meal.isCompleted ? "Sudah Makan" : "Belum")
                        .font(.caption2.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background((meal.isCompleted ? Color.green : EloraTheme.primary).opacity(0.12))
                        .foregroundStyle(meal.isCompleted ? Color.green : EloraTheme.primary)
                        .clipShape(Capsule())
                }
                .padding(.vertical, 4)
            }
        }
        .eloraCard()
    }
    
    private var deviceStatusSummaryCard: some View {
        Button {
            showingDeviceDetail = true
        } label: {
            HStack(spacing: 14) {
                Image(systemName: appState.isWatchPaired ? "applewatch" : "applewatch.slash")
                    .font(.title2)
                    .foregroundStyle(appState.isWatchPaired ? EloraTheme.primary : .red)
                    .frame(width: 44, height: 44)
                    .background(appState.isWatchPaired ? EloraTheme.primarySoft : Color.red.opacity(0.12))
                    .clipShape(Circle())
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(appState.deviceStatus.deviceName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    if appState.isWatchPaired {
                        HStack(spacing: 10) {
                            if let battery = appState.deviceStatus.batteryLevel {
                                Text("Baterai \(battery)%")
                            }
                            Text("•")
                            Text(appState.deviceStatus.connectionState.rawValue)
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    } else {
                        Text("Belum Tersambung • Ketuk untuk Masukkan Kode Jam")
                            .font(.caption.bold())
                            .foregroundStyle(EloraTheme.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .eloraCard()
        }
        .buttonStyle(.plain)
    }
    
    private func medStatusColor(_ status: MedicationConfirmationStatus) -> Color {
        switch status {
        case .taken: return .green
        case .unconfirmed: return EloraTheme.primary
        case .skipped: return .red
        }
    }
}

// MARK: - Detail Sheets

struct HealthSampleDetailSheet: View {
    let sample: HealthSample
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            List {
                Section("Ringkasan Pengukuran") {
                    LabeledContent("Parameter", value: sample.metric.rawValue)
                    LabeledContent("Hasil", value: sample.numericValue != nil ? "\(sample.formattedValue) \(sample.metric.unit)" : "Tidak Tersedia")
                    LabeledContent("Status Data") {
                        FreshnessBadge(freshness: sample.freshness)
                    }
                }
                
                Section("Informasi Sumber") {
                    LabeledContent("Perangkat", value: sample.sourceName)
                    if let ts = sample.timestamp {
                        LabeledContent("Waktu Pengukuran", value: ts.formatted(date: .abbreviated, time: .standard))
                    }
                    LabeledContent("Rentang Harian", value: sample.baselineRange)
                }
                
                if sample.isAnomaly, let reason = sample.anomalyReason {
                    Section("Catatan Pemantauan") {
                        VStack(alignment: .leading, spacing: 6) {
                            Label("Perlu Pengecekan Keluarga", systemImage: "exclamationmark.triangle.fill")
                                .font(.subheadline.bold())
                                .foregroundStyle(EloraTheme.primary)
                            Text(reason)
                                .font(.caption)
                        }
                    }
                }
            }
            .navigationTitle(sample.metric.rawValue)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Tutup") { dismiss() }
                }
            }
        }
    }
}

struct DeviceStatusDetailSheet: View {
    @Bindable var appState: EloraAppState
    @Environment(\.dismiss) private var dismiss
    @State private var codeInput = ""
    @FocusState private var isCodeFieldFocused: Bool
    
    var body: some View {
        NavigationStack {
            List {
                if appState.isWatchPaired {
                    Section("Perangkat Terhubung") {
                        LabeledContent("Model", value: appState.deviceStatus.deviceName)
                        LabeledContent("Sistem", value: appState.deviceStatus.watchOSVersion)
                        LabeledContent("Status", value: "Tersambung (\(appState.deviceStatus.connectionState.rawValue))")
                        if let batt = appState.deviceStatus.batteryLevel {
                            LabeledContent("Daya Baterai", value: "\(batt)%")
                        }
                        if let sync = appState.deviceStatus.lastSyncTime {
                            LabeledContent("Sinkronisasi Terakhir", value: sync.formatted(date: .abbreviated, time: .standard))
                        }
                    }
                    
                    if let success = appState.watchPairingSuccessMessage {
                        Section("Status Koneksi") {
                            EloraInlineFormMessageView(message: success, isError: false)
                        }
                    }
                    
                    Section("Sensor & Fitur") {
                        ForEach(appState.deviceStatus.capabilities) { cap in
                            HStack {
                                Label(cap.name, systemImage: cap.icon)
                                    .font(.subheadline)
                                Spacer()
                                SensorStatusBadge(status: cap.status)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    
                    Section {
                        Button(role: .destructive) {
                            withAnimation {
                                appState.disconnectAppleWatch()
                                codeInput = ""
                            }
                        } label: {
                            Label("Putuskan Koneksi Apple Watch dari HP", systemImage: "applewatch.slash")
                                .font(.subheadline.bold())
                        }
                    }
                } else {
                    WatchPairingLiveCodeSection(appState: appState)
                    
                    Section("Masukkan Kode di HP") {
                        TextField("Masukkan 6 digit kode jam", text: $codeInput)
                            .font(.system(.body, design: .monospaced).bold())
                            .focused($isCodeFieldFocused)
                            #if !os(watchOS)
                            .keyboardType(.numberPad)
                            #endif
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.done)
                            .onSubmit {
                                submitWatchCode()
                            }
                            .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                isCodeFieldFocused = true
                            }
                        
                        EloraInlineFormMessageView(message: appState.watchPairingErrorMessage, isError: true)
                        EloraInlineFormMessageView(message: appState.watchPairingSuccessMessage, isError: false)
                        
                        Button {
                            submitWatchCode()
                        } label: {
                            Label("Sambungkan ke Apple Watch", systemImage: "link.badge.plus")
                                .font(.subheadline.bold())
                                .foregroundStyle(EloraTheme.primary)
                        }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .eloraKeyboardDismissToolbar()
            .navigationTitle("Perangkat Apple Watch")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Selesai") {
                        isCodeFieldFocused = false
                        dismiss()
                    }
                }
            }
        }
    }
    
    private func submitWatchCode() {
        isCodeFieldFocused = false
        withAnimation {
            if appState.pairAppleWatchWithCode(codeInput) {
                codeInput = ""
            }
        }
    }
}

private struct WatchPairingLiveCodeSection: View {
    @Bindable var appState: EloraAppState
    @State private var showingWatchPreview = false
    
    var body: some View {
        Section("Petunjuk Penyambungan Apple Watch") {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: "applewatch.radiowaves.left.and.right")
                        .font(.title3)
                        .foregroundStyle(EloraTheme.primary)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Kode 6 Digit Hanya Muncul di Layar Jam")
                            .font(.subheadline.bold())
                            .foregroundStyle(.primary)
                        Text("Buka aplikasi ELORA pada Apple Watch lansia untuk melihat 6 digit kode penyambungan, lalu masukkan kode tersebut di bawah.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                
                Button {
                    showingWatchPreview = true
                } label: {
                    Label("Lihat Layar Apple Watch", systemImage: "applewatch")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(EloraTheme.primarySoft)
                        .foregroundStyle(EloraTheme.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(.vertical, 4)
            .sheet(isPresented: $showingWatchPreview) {
                NavigationStack {
                    EloraWatchSimulatorView(appState: appState)
                        .navigationTitle("Layar Apple Watch")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Tutup") {
                                    showingWatchPreview = false
                                }
                                .bold()
                            }
                        }
                }
            }
        }
    }
}

struct NotificationCenterSheet: View {
    @Bindable var appState: EloraAppState
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            List {
                if appState.notifications.isEmpty {
                    ContentUnavailableView("Belum Ada Pemberitahuan", systemImage: "bell.slash")
                } else {
                    ForEach(appState.notifications) { item in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(localizedCategoryLabel(item.category))
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(EloraTheme.primarySoft)
                                    .foregroundStyle(EloraTheme.primary)
                                    .clipShape(Capsule())
                                Spacer()
                                Text(item.createdAt, style: .relative)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Text(item.title)
                                .font(.subheadline.bold())
                                .fixedSize(horizontal: false, vertical: true)
                            Text(item.body)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineSpacing(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.vertical, 6)
                    }
                }
            }
            .navigationTitle("Pemberitahuan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Tandai Dibaca") {
                        for idx in appState.notifications.indices {
                            appState.notifications[idx].isRead = true
                        }
                    }
                    .font(.caption)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Tutup") { dismiss() }
                }
            }
        }
    }
    
    private func localizedCategoryLabel(_ category: String) -> String {
        switch category.uppercased() {
        case "EMERGENCY": return "DARURAT"
        case "HEALTH_ANOMALY": return "ANOMALI VITAL"
        case "MEDICATION_REMINDER": return "JADWAL OBAT"
        case "MEAL_REMINDER": return "JADWAL MAKAN"
        case "GEOFENCE_EXIT": return "ZONA AMAN"
        case "SYSTEM", "INFO": return "SISTEM"
        default: return category
        }
    }
}
