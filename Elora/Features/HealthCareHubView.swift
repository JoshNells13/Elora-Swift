import SwiftUI

struct HealthCareHubView: View {
    @Bindable var appState: EloraAppState
    @State private var selectedSection: CareHubSection = .health
    
    // Calendar Feature State (Shared across Obat & Jadwal Makan)
    @State private var selectedCalendarDate: Date = Date()
    @State private var showingFullCalendarPicker = false
    
    // Medication CRUD Sheet State
    @State private var showingMedicationForm = false
    @State private var medFormError: String? = nil
    @State private var editingMedicationId: UUID? = nil
    @State private var medName = ""
    @State private var medDosage = "1 Tablet"
    @State private var medTimeDate: Date = {
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        comps.hour = 8
        comps.minute = 0
        return Calendar.current.date(from: comps) ?? Date()
    }()
    @State private var medScheduledDate: Date = Date()
    @State private var medRepeatDays: Set<Int> = [1, 2, 3, 4, 5, 6, 7]
    @State private var medReminderEnabled = true
    @State private var medInstructions = ""
    @State private var medDoctor = ""
    @State private var medStock = 14
    
    // Meal Schedule CRUD Sheet State
    @State private var showingMealForm = false
    @State private var mealFormError: String? = nil
    @State private var editingMealId: UUID? = nil
    @State private var mealName = "Sarapan Pagi"
    @State private var mealTimeDate: Date = {
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        comps.hour = 7
        comps.minute = 0
        return Calendar.current.date(from: comps) ?? Date()
    }()
    @State private var mealScheduledDate: Date = Date()
    @State private var mealRepeatDays: Set<Int> = [1, 2, 3, 4, 5, 6, 7]
    @State private var mealReminderEnabled = true
    @State private var mealMenuRecommendation = ""
    @State private var mealNotes = ""
    
    // Medical ID & Elderly Profile CRUD Sheet States
    @State private var showingHospitalAndProfileForm = false
    @State private var hospitalProfileFormError: String? = nil
    @State private var editElderlyFullName = ""
    @State private var editElderlyNickname = ""
    @State private var editElderlyBirthDate = Date()
    @State private var editElderlyGender = "male"
    @State private var editElderlyPhone = ""
    @State private var editElderlyRelationship = "Ayah"
    @State private var editBloodType = "O+"
    @State private var editPreferredHospital = ""
    @State private var editPreferredHospitalPhone = ""
    @State private var editPreferredHospitalAddress = ""
    @State private var editPrimaryDoctor = ""
    @State private var editInsuranceNumber = ""
    @State private var editCriticalNotes = ""
    
    // Allergy CRUD Sheet State
    @State private var showingAllergyForm = false
    @State private var allergyFormError: String? = nil
    @State private var editingAllergyId: UUID? = nil
    @State private var allergySubstance = ""
    @State private var allergyReaction = ""
    @State private var allergySeverity = "Tinggi"
    
    // Medical Condition CRUD Sheet State
    @State private var showingConditionForm = false
    @State private var conditionFormError: String? = nil
    @State private var editingConditionId: UUID? = nil
    @State private var conditionName = ""
    @State private var conditionNotes = ""
    
    // Backup Emergency Contact (Tetangga / Rumah Sakit / Kerabat) CRUD Sheet State
    @State private var showingBackupContactForm = false
    @State private var backupContactFormError: String? = nil
    @State private var editingBackupContactId: UUID? = nil
    @State private var backupContactName = ""
    @State private var backupContactPhone = ""
    @State private var backupContactCategory: BackupContactCategory = .neighbor
    @State private var backupContactRelationNote = ""
    @State private var backupContactAddress = ""
    @State private var backupContactEscalationOrder = 3
    
    // Bagian Nutrisi telah dihapus, digantikan oleh Manajemen Jadwal Obat & Jadwal Makan dengan Kalender
    enum CareHubSection: String, CaseIterable {
        case health = "Kesehatan"
        case medication = "Jadwal Obat"
        case mealSchedule = "Jadwal Makan"
        case medicalID = "Kartu Medis"
    }
    
    private let weekdayOptions: [(day: Int, short: String, full: String)] = [
        (2, "Sen", "Senin"),
        (3, "Sel", "Selasa"),
        (4, "Rab", "Rabu"),
        (5, "Kam", "Kamis"),
        (6, "Jum", "Jumat"),
        (7, "Sab", "Sabtu"),
        (1, "Min", "Minggu")
    ]
    
    private var medicationsForSelectedDate: [MedicationSchedule] {
        appState.medications.filter { $0.isScheduled(for: selectedCalendarDate) }
    }
    
    private var mealsForSelectedDate: [MealSchedule] {
        appState.mealSchedules.filter { $0.isScheduled(for: selectedCalendarDate) }
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                EloraTheme.background.ignoresSafeArea()
                
                VStack(spacing: 0) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(CareHubSection.allCases, id: \.self) { sec in
                                Button {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        selectedSection = sec
                                    }
                                } label: {
                                    Text(sec.rawValue)
                                        .font(.subheadline.bold())
                                        .lineLimit(1)
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 9)
                                        .background(selectedSection == sec ? EloraTheme.primary : Color.white)
                                        .foregroundStyle(selectedSection == sec ? .white : EloraTheme.primary)
                                        .clipShape(Capsule())
                                        .overlay(
                                            Capsule().stroke(EloraTheme.cardBorder, lineWidth: 1)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                    }
                    
                    ScrollView {
                        if appState.isSkeletonLoading {
                            EloraSkeletonDashboardView()
                                .padding(.horizontal, 20)
                                .padding(.vertical, 14)
                        } else {
                            VStack(spacing: 20) {
                                switch selectedSection {
                                case .health:
                                    smartHealthSection
                                case .medication:
                                    scheduleCalendarCard
                                    medicationCRUDSection
                                case .mealSchedule:
                                    scheduleCalendarCard
                                    mealScheduleCRUDSection
                                case .medicalID:
                                    digitalMedicalIDSection
                                }
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 14)
                        }
                    }
                    .refreshable {
                        await appState.triggerSkeletonRefresh()
                    }
                }
            }
            .navigationTitle("Kesehatan & Jadwal")
            .navigationBarTitleDisplayMode(.inline)
            .eloraPageHeaderLogo(subtitle: "Perawatan")
            .sheet(isPresented: $showingMedicationForm) {
                medicationFormSheet
            }
            .sheet(isPresented: $showingMealForm) {
                mealScheduleFormSheet
            }
            .sheet(isPresented: $showingFullCalendarPicker) {
                fullCalendarSheet
            }
            .sheet(isPresented: $showingHospitalAndProfileForm) {
                hospitalAndProfileFormSheet
            }
            .sheet(isPresented: $showingAllergyForm) {
                allergyFormSheet
            }
            .sheet(isPresented: $showingConditionForm) {
                conditionFormSheet
            }
            .sheet(isPresented: $showingBackupContactForm) {
                backupContactFormSheet
            }
        }
    }
    
    // MARK: - Interactive Calendar Bar (Fitur Kalender Jadwal Obat & Makan)
    
    private var scheduleCalendarCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Kalender Jadwal & Pengingat", systemImage: "calendar.badge.clock")
                    .font(.headline)
                    .foregroundStyle(EloraTheme.primary)
                Spacer()
                Button {
                    showingFullCalendarPicker = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "calendar")
                        Text(selectedCalendarDate.formatted(.dateTime.day().month(.abbreviated).year()))
                    }
                    .font(.caption.bold())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(EloraTheme.primarySoft)
                    .foregroundStyle(EloraTheme.primary)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            
            // Strip Mingguan 7 Hari
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(-3...7, id: \.self) { offset in
                        let dayDate = Calendar.current.date(byAdding: .day, value: offset, to: Date()) ?? Date()
                        let isSelected = Calendar.current.isDate(dayDate, inSameDayAs: selectedCalendarDate)
                        let isToday = Calendar.current.isDateInToday(dayDate)
                        
                        Button {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                selectedCalendarDate = dayDate
                            }
                        } label: {
                            VStack(spacing: 4) {
                                Text(dayDate.formatted(.dateTime.weekday(.abbreviated)))
                                    .font(.caption2.bold())
                                    .foregroundStyle(isSelected ? .white : .secondary)
                                Text(dayDate.formatted(.dateTime.day()))
                                    .font(.subheadline.bold())
                                    .foregroundStyle(isSelected ? .white : .primary)
                                Circle()
                                    .fill(isSelected ? Color.white : (isToday ? EloraTheme.primary : Color.clear))
                                    .frame(width: 5, height: 5)
                            }
                            .frame(width: 46, height: 64)
                            .background(isSelected ? EloraTheme.primary : EloraTheme.primarySoft.opacity(0.6))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            
            HStack {
                Text("Hari dipilih: \(selectedCalendarDate.formatted(.dateTime.weekday(.wide).day().month(.wide)))")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if !Calendar.current.isDateInToday(selectedCalendarDate) {
                    Button("Hari Ini") {
                        withAnimation {
                            selectedCalendarDate = Date()
                        }
                    }
                    .font(.caption.bold())
                    .foregroundStyle(EloraTheme.primary)
                }
            }
        }
        .eloraCard()
    }
    
    private var fullCalendarSheet: some View {
        NavigationStack {
            VStack(spacing: 16) {
                #if os(watchOS)
                DatePicker(
                    "Pilih Tanggal Jadwal",
                    selection: $selectedCalendarDate,
                    displayedComponents: [.date]
                )
                .tint(EloraTheme.primary)
                .padding()
                #else
                DatePicker(
                    "Pilih Tanggal Jadwal",
                    selection: $selectedCalendarDate,
                    displayedComponents: [.date]
                )
                .datePickerStyle(.graphical)
                .tint(EloraTheme.primary)
                .padding()
                #endif
                
                VStack(alignment: .leading, spacing: 8) {
                    Text("Ringkasan pada \(selectedCalendarDate.formatted(date: .abbreviated, time: .omitted)):")
                        .font(.subheadline.bold())
                    HStack(spacing: 14) {
                        Label("\(medicationsForSelectedDate.count) Jadwal Obat", systemImage: "pills.fill")
                            .font(.caption.bold())
                            .foregroundStyle(EloraTheme.primary)
                        Label("\(mealsForSelectedDate.count) Jadwal Makan", systemImage: "fork.knife")
                            .font(.caption.bold())
                            .foregroundStyle(EloraTheme.primary)
                    }
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(EloraTheme.primarySoft)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .padding(.horizontal)
                
                Spacer()
            }
            .navigationTitle("Kalender Jadwal Lansia")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Selesai") {
                        showingFullCalendarPicker = false
                    }
                    .bold()
                }
            }
        }
    }
    
    // MARK: - 1. Smart Health Monitoring (Lengkap: Jantung, SpO2, Stres, Jam Tidur, Tekanan Darah, Suhu, Deteksi Jatuh)
    
    private var smartHealthSection: some View {
        VStack(spacing: 18) {
            watchConnectionStatusCard
            
            if !appState.isWatchPaired || appState.healthSamples.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "applewatch.slash")
                        .font(.system(size: 38))
                        .foregroundStyle(EloraTheme.primary)
                    Text("Belum Ada Data Kesehatan dari Apple Watch")
                        .font(.headline)
                    Text("Koneksi Apple Watch belum tersambung atau telah diputuskan. Sambungkan kode 6 angka dari layar Apple Watch lansia untuk mulai menerima data detak jantung, SpO2, deteksi jatuh, dan tanda vital.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(24)
                .frame(maxWidth: .infinity)
                .eloraCard()
            } else {
                ForEach(appState.healthSamples) { sample in
                    healthSampleDetailCard(sample)
                }
            }
        }
    }
    
    private func healthSampleDetailCard(_ sample: HealthSample) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(sample.metric.rawValue, systemImage: sample.metric.icon)
                    .font(.headline)
                    .foregroundStyle(sample.isAnomaly ? .red : EloraTheme.primary)
                Spacer()
                if appState.isWatchPaired {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 6, height: 6)
                        Text("WATCH AKTIF")
                            .font(.system(size: 9, weight: .black, design: .rounded))
                            .foregroundStyle(.green)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.green.opacity(0.12))
                    .clipShape(Capsule())
                }
                FreshnessBadge(freshness: sample.freshness)
            }
            
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(sample.formattedValue)
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(sample.numericValue == nil ? Color.secondary : (sample.isAnomaly ? Color.red : Color.primary))
                    .contentTransition(.numericText())
                if sample.numericValue != nil && sample.metric != .fallDetection {
                    Text(sample.metric.unit)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            
            // Mini Riwayat Pembacaan Terakhir (Live Trend)
            if sample.historicalValues.count > 1 && sample.metric != .fallDetection {
                HStack(spacing: 6) {
                    Image(systemName: "waveform.path.ecg")
                        .font(.caption2)
                        .foregroundStyle(EloraTheme.primary)
                    Text("Riwayat sensor:")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(formattedHistoryTrail(for: sample))
                        .font(.caption2.monospaced().bold())
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                }
            }
            
            Text("Rentang harian: \(sample.baselineRange)")
                .font(.caption)
                .foregroundStyle(.secondary)
            
            if let ts = sample.timestamp {
                Text("\(sample.sourceName) • Diperbarui \(ts.formatted(date: .omitted, time: .standard))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            
            if sample.isAnomaly, let reason = sample.anomalyReason {
                VStack(alignment: .leading, spacing: 4) {
                    Label("Perlu Pengecekan Keluarga", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption.bold())
                        .foregroundStyle(.red)
                    Text(reason)
                        .font(.caption)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.red.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .eloraCard()
    }
    
    private func formattedHistoryTrail(for sample: HealthSample) -> String {
        sample.historicalValues.suffix(5).map { val in
            if sample.metric == .sleep || sample.metric == .bodyTemperature {
                return String(format: "%.1f", val)
            } else {
                return "\(Int(val))"
            }
        }.joined(separator: " → ")
    }
    
    private var watchConnectionStatusCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(appState.isWatchPaired ? Color.green.opacity(0.15) : EloraTheme.primarySoft)
                        .frame(width: 40, height: 40)
                    Image(systemName: appState.isWatchPaired ? "applewatch.radiowaves.left.and.right" : "applewatch.slash")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(appState.isWatchPaired ? .green : EloraTheme.primary)
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text("Sinkronisasi Sensor Apple Watch")
                            .font(.subheadline.bold())
                        if appState.isWatchPaired {
                            Text("TERHUBUNG")
                                .font(.system(size: 9, weight: .black, design: .rounded))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.green)
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                        }
                    }
                    Text(
                        appState.isWatchPaired
                        ? "Data kesehatan vital & sensor deteksi jatuh dari Apple Watch lansia tersinkronisasi otomatis secara real-time."
                        : "Sambungkan kode Apple Watch terlebih dahulu di tab Beranda atau Profil agar data kesehatan mengalir otomatis."
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                Spacer()
            }
            
            if appState.isWatchPaired {
                Divider()
                
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    liveMiniStatPill(title: "Detak Jantung", value: "\(appState.liveSimulatedHeartRate) BPM", icon: "heart.fill", color: .red)
                    liveMiniStatPill(title: "Saturasi SpO2", value: "\(appState.liveSimulatedSpO2)%", icon: "lungs.fill", color: EloraTheme.primary)
                    liveMiniStatPill(title: "Stres HRV", value: "\(appState.liveSimulatedStress)", icon: "brain.head.profile.fill", color: .orange)
                    let fallCount = Int(appState.healthSamples.first(where: { $0.metric == .fallDetection })?.numericValue ?? 0)
                    let hasActiveFall = appState.activeEmergencyEvents.contains(where: { $0.eventType == .fallSuspected })
                    liveMiniStatPill(
                        title: "Deteksi Jatuh",
                        value: fallCount > 0 ? "Terdeteksi (\(fallCount))" : "Aman (0)",
                        icon: "figure.fall",
                        color: hasActiveFall ? .red : (fallCount > 0 ? .orange : .green)
                    )
                }
            }
        }
        .eloraCard()
    }
    
    private func liveMiniStatPill(title: String, value: String, icon: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(color)
                Text(title)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Text(value)
                .font(.caption.bold())
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .contentTransition(.numericText())
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(EloraTheme.primarySoft.opacity(0.55))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
    
    // MARK: - 2. CRUD Manajemen Jadwal Obat & Pengingat Waktu/Hari
    
    private var medicationCRUDSection: some View {
        VStack(spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Manajemen Jadwal Obat")
                        .font(.headline)
                    Text("\(medicationsForSelectedDate.count) jadwal pada tanggal terpilih")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    openCreateMedicationForm()
                } label: {
                    Label("Tambah Obat", systemImage: "plus.circle.fill")
                        .font(.caption.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(EloraTheme.primary)
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            
            if medicationsForSelectedDate.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "pills.circle")
                        .font(.system(size: 38))
                        .foregroundStyle(EloraTheme.primary)
                    Text("Belum Ada Jadwal Obat di Tanggal Ini")
                        .font(.subheadline.bold())
                    Text("Ketuk '+ Tambah Obat' untuk membuat jadwal minum obat baru beserta pengingat otomatis saat hari & jam tiba.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(22)
                .frame(maxWidth: .infinity)
                .eloraCard()
            } else {
                ForEach(medicationsForSelectedDate) { med in
                    medicationCard(med)
                }
            }
        }
    }
    
    private func medicationCard(_ med: MedicationSchedule) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(med.medicineName)
                        .font(.title3.bold())
                    Text("\(med.dosage) • \(med.prescribedBy)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 6) {
                    HStack(spacing: 4) {
                        Image(systemName: med.reminderEnabled ? "bell.badge.fill" : "bell.slash")
                            .font(.caption2)
                        Text(med.timeString)
                            .font(.caption.bold())
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(EloraTheme.primarySoft)
                    .foregroundStyle(EloraTheme.primary)
                    .clipShape(Capsule())
                    
                    HStack(spacing: 10) {
                        Button {
                            openEditMedicationForm(med)
                        } label: {
                            Label("Edit", systemImage: "pencil")
                                .font(.caption2.bold())
                                .foregroundStyle(EloraTheme.primary)
                        }
                        .buttonStyle(.plain)
                        
                        Button(role: .destructive) {
                            appState.deleteMedicationSchedule(id: med.id)
                        } label: {
                            Label("Hapus", systemImage: "trash")
                                .font(.caption2.bold())
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            
            Text(med.instructions)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            
            // Info Hari & Pengingat
            HStack(spacing: 6) {
                Image(systemName: "calendar")
                    .font(.caption2)
                    .foregroundStyle(EloraTheme.primary)
                Text("Hari: \(formatRepeatDaysLabel(med.repeatDays))")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(med.reminderEnabled ? "Alarm Pengingat Aktif" : "Pengingat Nonaktif")
                    .font(.caption2.bold())
                    .foregroundStyle(med.reminderEnabled ? .green : .secondary)
            }
            
            HStack {
                Text(med.status.rawValue)
                    .font(.caption.bold())
                    .foregroundStyle(medStatusColor(med.status))
                Spacer()
                Text("Persediaan: \(med.remainingStock)")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(med.needsRefill ? .red : .secondary)
            }
            
            if med.needsRefill {
                Label("Persediaan obat hampir habis, segera siapkan isi ulang.", systemImage: "exclamationmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            
            HStack(spacing: 12) {
                Button {
                    appState.confirmMedication(
                        id: med.id,
                        status: .taken,
                        actor: appState.currentUser.fullName
                    )
                } label: {
                    Label("Sudah Diminum", systemImage: "checkmark.circle.fill")
                        .font(.subheadline.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(EloraTheme.primary)
                
                Button {
                    appState.confirmMedication(
                        id: med.id,
                        status: .skipped,
                        actor: appState.currentUser.fullName
                    )
                } label: {
                    Text("Dilewati")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.bordered)
                .tint(.secondary)
            }
            
            Button {
                appState.triggerMedicationScheduleAlert(id: med.id)
            } label: {
                Label("Bunyikan Pengingat Waktu Obat Sekarang (\(med.timeString))", systemImage: "bell.and.waves.left.and.right.fill")
                    .font(.caption.bold())
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(EloraTheme.primarySoft)
                    .foregroundStyle(EloraTheme.primary)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .eloraCard()
    }
    
    private func medStatusColor(_ status: MedicationConfirmationStatus) -> Color {
        switch status {
        case .taken: return .green
        case .unconfirmed: return EloraTheme.primary
        case .skipped: return .red
        }
    }
    
    // MARK: - 3. CRUD Manajemen Jadwal Makan & Pengingat Waktu/Hari
    
    private var mealScheduleCRUDSection: some View {
        VStack(spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Manajemen Jadwal Makan")
                        .font(.headline)
                    Text("\(mealsForSelectedDate.count) jadwal makan pada tanggal terpilih")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    openCreateMealForm()
                } label: {
                    Label("Tambah Makan", systemImage: "plus.circle.fill")
                        .font(.caption.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(EloraTheme.primary)
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            
            if mealsForSelectedDate.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "fork.knife.circle")
                        .font(.system(size: 38))
                        .foregroundStyle(EloraTheme.primary)
                    Text("Belum Ada Jadwal Makan di Tanggal Ini")
                        .font(.subheadline.bold())
                    Text("Ketuk '+ Tambah Makan' untuk menambahkan jadwal makan lansia beserta pengingat otomatis saat hari & jam tiba.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(22)
                .frame(maxWidth: .infinity)
                .eloraCard()
            } else {
                ForEach(mealsForSelectedDate) { meal in
                    mealCard(meal)
                }
            }
        }
    }
    
    private func mealCard(_ meal: MealSchedule) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Image(systemName: "fork.knife.circle.fill")
                            .foregroundStyle(EloraTheme.primary)
                        Text(meal.mealName)
                            .font(.title3.bold())
                    }
                    Text(meal.menuRecommendation)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if !meal.notes.isEmpty {
                        Text("Catatan: \(meal.notes)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 6) {
                    HStack(spacing: 4) {
                        Image(systemName: meal.reminderEnabled ? "bell.badge.fill" : "bell.slash")
                            .font(.caption2)
                        Text(meal.timeString)
                            .font(.caption.bold())
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(EloraTheme.primarySoft)
                    .foregroundStyle(EloraTheme.primary)
                    .clipShape(Capsule())
                    
                    HStack(spacing: 10) {
                        Button {
                            openEditMealForm(meal)
                        } label: {
                            Label("Edit", systemImage: "pencil")
                                .font(.caption2.bold())
                                .foregroundStyle(EloraTheme.primary)
                        }
                        .buttonStyle(.plain)
                        
                        Button(role: .destructive) {
                            appState.deleteMealSchedule(id: meal.id)
                        } label: {
                            Label("Hapus", systemImage: "trash")
                                .font(.caption2.bold())
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            
            HStack(spacing: 6) {
                Image(systemName: "calendar")
                    .font(.caption2)
                    .foregroundStyle(EloraTheme.primary)
                Text("Hari: \(formatRepeatDaysLabel(meal.repeatDays))")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(meal.reminderEnabled ? "Alarm Pengingat Aktif" : "Pengingat Nonaktif")
                    .font(.caption2.bold())
                    .foregroundStyle(meal.reminderEnabled ? .green : .secondary)
            }
            
            HStack(spacing: 10) {
                Button {
                    appState.confirmMealSchedule(id: meal.id, actor: appState.currentUser.fullName)
                } label: {
                    Label(meal.isCompleted ? "Sudah Makan" : "Konfirmasi Sudah Makan", systemImage: "checkmark.circle.fill")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(meal.isCompleted ? Color.green : EloraTheme.primary)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                }
                .buttonStyle(.plain)
                
                Button {
                    appState.triggerMealScheduleAlert(id: meal.id)
                } label: {
                    Label("Ingatkan Sekarang", systemImage: "bell.and.waves.left.and.right.fill")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(EloraTheme.primarySoft)
                        .foregroundStyle(EloraTheme.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .eloraCard()
    }
    
    // MARK: - 4. Digital Medical ID & Full CRUD Data Lansia + Kontak Cadangan (Alergi, Riwayat Medis, RS Biasa, Tetangga & RS)
    
    private var digitalMedicalIDSection: some View {
        VStack(spacing: 18) {
            // 1. Kartu Identitas Lansia, Golongan Darah & Rumah Sakit Rujukan Biasa
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Label("Profil Medis & RS Rujukan Lansia", systemImage: "cross.case.fill")
                        .font(.headline)
                        .foregroundStyle(EloraTheme.primary)
                    Spacer()
                    let bloodDisplay = (appState.medicalID.bloodType.isEmpty || appState.medicalID.bloodType == "-") ? "Belum diisi" : appState.medicalID.bloodType
                    Text("Gol. Darah \(bloodDisplay)")
                        .font(.caption.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.red.opacity(0.12))
                        .foregroundStyle(.red)
                        .clipShape(Capsule())
                }
                
                HStack(spacing: 8) {
                    ForEach(MedicalIDAccessMode.allCases, id: \.self) { mode in
                        Button {
                            appState.switchMedicalIDAccessMode(mode)
                        } label: {
                            Text(mode.rawValue)
                                .font(.caption.bold())
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(appState.medicalIDAccessMode == mode ? EloraTheme.primary : EloraTheme.primarySoft)
                                .foregroundStyle(appState.medicalIDAccessMode == mode ? .white : EloraTheme.primary)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                
                Divider()
                
                LabeledContent("Nama Lengkap", value: appState.currentElderly?.fullName ?? appState.medicalID.fullName)
                    .font(.subheadline)
                let nickVal = appState.currentElderly?.nickname ?? ""
                LabeledContent("Nama Panggilan", value: nickVal.isEmpty ? "Belum diisi" : nickVal)
                    .font(.subheadline)
                let relVal = appState.currentElderly?.relationship ?? ""
                LabeledContent("Hubungan", value: relVal.isEmpty ? "Belum diisi" : relVal)
                    .font(.subheadline)
                let genderVal: String = {
                    let g = (appState.currentElderly?.gender ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    if g.isEmpty { return "Belum diisi" }
                    if g == "female" || g == "perempuan" { return "Perempuan" }
                    return "Laki-laki"
                }()
                LabeledContent("Jenis Kelamin", value: genderVal)
                    .font(.subheadline)
                LabeledContent("Tanggal Lahir", value: appState.keepElderlyProfileFieldsEmptyUntilEdited ? "Belum diisi" : (appState.currentElderly?.dateOfBirth ?? appState.medicalID.dateOfBirth).formatted(date: .abbreviated, time: .omitted))
                    .font(.subheadline)
                LabeledContent("Telepon Lansia", value: (appState.currentElderly?.phone.isEmpty == false) ? (appState.currentElderly?.phone ?? "Belum diisi") : "Belum diisi")
                    .font(.subheadline)
                
                Divider()
                
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: "building.2.crop.circle.fill")
                            .foregroundStyle(EloraTheme.primary)
                        Text("Rumah Sakit Rujukan Biasa:")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)
                    }
                    let hospDisplay = (appState.medicalID.preferredHospital.isEmpty || appState.medicalID.preferredHospital == "-") ? "Belum diisi" : appState.medicalID.preferredHospital
                    Text(hospDisplay)
                        .font(.subheadline.bold())
                    if !appState.medicalID.preferredHospitalPhone.isEmpty {
                        Text("Telepon IGD/RS: \(appState.medicalID.preferredHospitalPhone)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if !appState.medicalID.preferredHospitalAddress.isEmpty {
                        Text("Alamat/Layanan: \(appState.medicalID.preferredHospitalAddress)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(EloraTheme.primarySoft.opacity(0.65))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                
                LabeledContent("Dokter Utama", value: appState.medicalID.primaryDoctorName.isEmpty ? "Belum diisi" : appState.medicalID.primaryDoctorName)
                    .font(.caption)
                LabeledContent("BPJS / Asuransi", value: appState.medicalID.insuranceOrBPJSNumber.isEmpty ? "Belum diisi" : appState.medicalID.insuranceOrBPJSNumber)
                    .font(.caption)
                
                if !appState.medicalID.criticalNotes.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Catatan Medis Darurat:")
                            .font(.caption.bold())
                            .foregroundStyle(.red)
                        Text(appState.medicalID.criticalNotes)
                            .font(.caption)
                            .foregroundStyle(.primary)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.red.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                
                Button {
                    openHospitalAndProfileEditor()
                } label: {
                    Label("Edit Identitas Lansia, Gol. Darah & RS Rujukan", systemImage: "pencil.circle.fill")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(EloraTheme.primary)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .eloraCard()
            
            // 2. CRUD Daftar Alergi Lansia
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Label("Daftar Alergi Lansia (\(appState.medicalID.allergyItems.count))", systemImage: "allergens.fill")
                        .font(.headline)
                        .foregroundStyle(.red)
                    Spacer()
                    Button {
                        openCreateAllergyForm()
                    } label: {
                        Label("Tambah Alergi", systemImage: "plus.circle.fill")
                            .font(.caption.bold())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.red)
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                
                if appState.medicalID.allergyItems.isEmpty {
                    Text("Belum ada data alergi obat atau makanan tercatat. Ketuk '+ Tambah Alergi' untuk menambahkan.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 4)
                } else {
                    ForEach(appState.medicalID.allergyItems) { item in
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.red)
                                .padding(.top, 2)
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(item.substance)
                                        .font(.subheadline.bold())
                                    if !item.severityNote.isEmpty {
                                        Text(item.severityNote)
                                            .font(.caption2.bold())
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 2)
                                            .background(Color.red.opacity(0.14))
                                            .foregroundStyle(.red)
                                            .clipShape(Capsule())
                                    }
                                }
                                if !item.reaction.isEmpty {
                                    Text("Reaksi: \(item.reaction)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            HStack(spacing: 10) {
                                Button {
                                    openEditAllergyForm(item)
                                } label: {
                                    Image(systemName: "pencil.circle.fill")
                                        .font(.title3)
                                        .foregroundStyle(EloraTheme.primary)
                                }
                                .buttonStyle(.plain)
                                
                                Button(role: .destructive) {
                                    appState.deleteMedicalAllergy(id: item.id)
                                } label: {
                                    Image(systemName: "trash.circle.fill")
                                        .font(.title3)
                                        .foregroundStyle(.red)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(12)
                        .background(Color.red.opacity(0.06))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }
            .eloraCard()
            
            // 3. CRUD Riwayat Penyakit & Kondisi Medis Lansia
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Label("Riwayat & Kondisi Medis (\(appState.medicalID.conditionItems.count))", systemImage: "heart.text.square.fill")
                        .font(.headline)
                        .foregroundStyle(EloraTheme.primary)
                    Spacer()
                    Button {
                        openCreateConditionForm()
                    } label: {
                        Label("Tambah Kondisi", systemImage: "plus.circle.fill")
                            .font(.caption.bold())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(EloraTheme.primary)
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                
                if appState.medicalID.conditionItems.isEmpty {
                    Text("Belum ada riwayat penyakit atau kondisi medis tercatat. Ketuk '+ Tambah Kondisi' untuk menambahkan.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 4)
                } else {
                    ForEach(appState.medicalID.conditionItems) { item in
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "stethoscope.circle.fill")
                                .foregroundStyle(EloraTheme.primary)
                                .padding(.top, 2)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.name)
                                    .font(.subheadline.bold())
                                if !item.notes.isEmpty {
                                    Text("Catatan: \(item.notes)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            HStack(spacing: 10) {
                                Button {
                                    openEditConditionForm(item)
                                } label: {
                                    Image(systemName: "pencil.circle.fill")
                                        .font(.title3)
                                        .foregroundStyle(EloraTheme.primary)
                                }
                                .buttonStyle(.plain)
                                
                                Button(role: .destructive) {
                                    appState.deleteMedicalCondition(id: item.id)
                                } label: {
                                    Image(systemName: "trash.circle.fill")
                                        .font(.title3)
                                        .foregroundStyle(.red)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(12)
                        .background(EloraTheme.primarySoft.opacity(0.65))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }
            .eloraCard()
            
            // 4. CRUD Kontak Cadangan & Darurat (Tetangga, Rumah Sakit, Kerabat)
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Label("Kontak Cadangan (Tetangga & RS)", systemImage: "person.2.wave.2.fill")
                            .font(.headline)
                            .foregroundStyle(EloraTheme.primary)
                        Text("Dihubungi otomatis dalam rantai eskalasi darurat bila keluarga utama belum merespons")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        openCreateBackupContactForm()
                    } label: {
                        Label("Tambah Kontak", systemImage: "plus.circle.fill")
                            .font(.caption.bold())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(EloraTheme.primary)
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                
                if appState.medicalID.backupContacts.isEmpty {
                    Text("Belum ada kontak cadangan seperti tetangga atau rumah sakit. Ketuk '+ Tambah Kontak' untuk menambahkan.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(appState.medicalID.backupContacts) { contact in
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: contact.category.icon)
                                .font(.title3)
                                .foregroundStyle(contact.category == .hospital ? .red : EloraTheme.primary)
                                .frame(width: 36, height: 36)
                                .background(contact.category == .hospital ? Color.red.opacity(0.12) : EloraTheme.primarySoft)
                                .clipShape(Circle())
                            
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(contact.name)
                                        .font(.subheadline.bold())
                                    Text(contact.category.shortBadge)
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(contact.category == .hospital ? Color.red.opacity(0.12) : EloraTheme.primarySoft)
                                        .foregroundStyle(contact.category == .hospital ? .red : EloraTheme.primary)
                                        .clipShape(Capsule())
                                }
                                Text("Telepon: \(contact.phone) • Prioritas Eskalasi Tier \(contact.escalationOrder)")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.primary)
                                if !contact.relationshipOrNote.isEmpty {
                                    Text(contact.relationshipOrNote)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                if !contact.addressOrDetail.isEmpty {
                                    Text("Lokasi/Detail: \(contact.addressOrDetail)")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            HStack(spacing: 10) {
                                Button {
                                    openEditBackupContactForm(contact)
                                } label: {
                                    Image(systemName: "pencil.circle.fill")
                                        .font(.title3)
                                        .foregroundStyle(EloraTheme.primary)
                                }
                                .buttonStyle(.plain)
                                
                                Button(role: .destructive) {
                                    appState.deleteBackupEmergencyContact(id: contact.id)
                                } label: {
                                    Image(systemName: "trash.circle.fill")
                                        .font(.title3)
                                        .foregroundStyle(.red)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(12)
                        .background(EloraTheme.primarySoft.opacity(0.5))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }
            .eloraCard()
        }
    }
    
    // MARK: - Form Sheets (CRUD Obat & CRUD Makan dengan Kalender & Jam)
    
    private var medicationFormSheet: some View {
        NavigationStack {
            Form {
                if let error = medFormError {
                    Section {
                        EloraInlineFormMessageView(message: error, isError: true)
                    }
                }
                
                Section("Informasi Obat") {
                    TextField("Nama Obat (mis. Amlodipine 5mg)", text: $medName)
                    TextField("Dosis (mis. 1 Tablet)", text: $medDosage)
                    TextField("Petunjuk Konsumsi", text: $medInstructions)
                    TextField("Dokter Penanggung Jawab", text: $medDoctor)
                    Stepper("Persediaan Obat: \(medStock)", value: $medStock, in: 1...200)
                }
                
                Section("Kalender Hari, Jam & Pengingat Otomatis") {
                    DatePicker("Tanggal Mulai", selection: $medScheduledDate, displayedComponents: [.date])
                    DatePicker("Jam Minum Obat", selection: $medTimeDate, displayedComponents: [.hourAndMinute])
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Hari Pengingat:")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)
                        HStack(spacing: 6) {
                            ForEach(weekdayOptions, id: \.day) { item in
                                let isSelected = medRepeatDays.contains(item.day)
                                Button {
                                    if isSelected && medRepeatDays.count > 1 {
                                        medRepeatDays.remove(item.day)
                                    } else {
                                        medRepeatDays.insert(item.day)
                                    }
                                } label: {
                                    Text(item.short)
                                        .font(.caption2.bold())
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 7)
                                        .background(isSelected ? EloraTheme.primary : EloraTheme.primarySoft)
                                        .foregroundStyle(isSelected ? .white : EloraTheme.primary)
                                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                    
                    Toggle("Aktifkan Alarm Pengingat Saat Hari & Jam Tiba", isOn: $medReminderEnabled)
                        .tint(EloraTheme.primary)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .eloraKeyboardDismissToolbar()
            .navigationTitle(editingMedicationId == nil ? "Tambah Jadwal Obat" : "Edit Jadwal Obat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") {
                        medFormError = nil
                        showingMedicationForm = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Simpan") {
                        saveMedicationForm()
                    }
                    .bold()
                }
            }
        }
    }
    
    private var mealScheduleFormSheet: some View {
        NavigationStack {
            Form {
                if let error = mealFormError {
                    Section {
                        EloraInlineFormMessageView(message: error, isError: true)
                    }
                }
                
                Section("Informasi Jadwal Makan") {
                    TextField("Waktu Makan (mis. Sarapan Pagi / Makan Siang)", text: $mealName)
                    TextField("Menu Makanan & Minuman", text: $mealMenuRecommendation, axis: .vertical)
                        .lineLimit(2...4)
                    TextField("Catatan Tambahan (Opsional)", text: $mealNotes)
                }
                
                Section("Kalender Hari, Jam & Pengingat Otomatis") {
                    DatePicker("Tanggal Jadwal", selection: $mealScheduledDate, displayedComponents: [.date])
                    DatePicker("Jam Makan", selection: $mealTimeDate, displayedComponents: [.hourAndMinute])
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Hari Pengingat:")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)
                        HStack(spacing: 6) {
                            ForEach(weekdayOptions, id: \.day) { item in
                                let isSelected = mealRepeatDays.contains(item.day)
                                Button {
                                    if isSelected && mealRepeatDays.count > 1 {
                                        mealRepeatDays.remove(item.day)
                                    } else {
                                        mealRepeatDays.insert(item.day)
                                    }
                                } label: {
                                    Text(item.short)
                                        .font(.caption2.bold())
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 7)
                                        .background(isSelected ? EloraTheme.primary : EloraTheme.primarySoft)
                                        .foregroundStyle(isSelected ? .white : EloraTheme.primary)
                                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                    
                    Toggle("Aktifkan Alarm Pengingat Saat Hari & Jam Tiba", isOn: $mealReminderEnabled)
                        .tint(EloraTheme.primary)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .eloraKeyboardDismissToolbar()
            .navigationTitle(editingMealId == nil ? "Tambah Jadwal Makan" : "Edit Jadwal Makan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") {
                        mealFormError = nil
                        showingMealForm = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Simpan") {
                        saveMealForm()
                    }
                    .bold()
                }
            }
        }
    }
    
    // MARK: - Form Helpers
    
    private func formatTimeDateToString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return "\(formatter.string(from: date)) WIB"
    }
    
    private func parseTimeStringToDate(_ str: String) -> Date {
        let digits = str.components(separatedBy: CharacterSet.decimalDigits.inverted).filter { !$0.isEmpty }
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        comps.hour = digits.indices.contains(0) ? (Int(digits[0]) ?? 8) : 8
        comps.minute = digits.indices.contains(1) ? (Int(digits[1]) ?? 0) : 0
        return Calendar.current.date(from: comps) ?? Date()
    }
    
    private func formatRepeatDaysLabel(_ days: [Int]) -> String {
        if days.count == 7 {
            return "Setiap Hari"
        }
        let sorted = weekdayOptions.filter { days.contains($0.day) }.map { $0.short }
        return sorted.joined(separator: ", ")
    }
    
    private func openCreateMedicationForm() {
        medFormError = nil
        editingMedicationId = nil
        medName = ""
        medDosage = "1 Tablet"
        medTimeDate = parseTimeStringToDate("08:00")
        medScheduledDate = selectedCalendarDate
        medRepeatDays = [1, 2, 3, 4, 5, 6, 7]
        medReminderEnabled = true
        medInstructions = ""
        medDoctor = ""
        medStock = 30
        showingMedicationForm = true
    }
    
    private func openEditMedicationForm(_ med: MedicationSchedule) {
        medFormError = nil
        editingMedicationId = med.id
        medName = med.medicineName
        medDosage = med.dosage
        medTimeDate = parseTimeStringToDate(med.timeString)
        medScheduledDate = med.scheduledDate
        medRepeatDays = Set(med.repeatDays)
        medReminderEnabled = med.reminderEnabled
        medInstructions = med.instructions
        medDoctor = med.prescribedBy
        medStock = med.remainingStock
        showingMedicationForm = true
    }
    
    private func saveMedicationForm() {
        let trimmedName = medName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDosage = medDosage.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            medFormError = "Nama obat wajib diisi (contoh: Amlodipine 5mg)."
            appState.showFeedback(
                type: .error,
                title: "Data Obat Belum Lengkap",
                message: "Mohon isi nama obat terlebih dahulu."
            )
            return
        }
        guard !trimmedDosage.isEmpty else {
            medFormError = "Dosis obat wajib diisi (contoh: 1 Tablet)."
            appState.showFeedback(
                type: .error,
                title: "Dosis Obat Diperlukan",
                message: "Mohon isi dosis obat agar pengingat lebih akurat."
            )
            return
        }
        medFormError = nil
        let formattedTime = formatTimeDateToString(medTimeDate)
        let sortedDays = Array(medRepeatDays).sorted()
        
        if let editId = editingMedicationId {
            appState.updateMedicationSchedule(
                id: editId,
                name: trimmedName,
                dosage: trimmedDosage,
                timeString: formattedTime,
                instructions: medInstructions,
                prescribedBy: medDoctor,
                stock: medStock,
                scheduledDate: medScheduledDate,
                repeatDays: sortedDays,
                reminderEnabled: medReminderEnabled
            )
        } else {
            appState.addMedicationSchedule(
                name: trimmedName,
                dosage: trimmedDosage,
                timeString: formattedTime,
                instructions: medInstructions,
                prescribedBy: medDoctor,
                stock: medStock,
                scheduledDate: medScheduledDate,
                repeatDays: sortedDays,
                reminderEnabled: medReminderEnabled
            )
        }
        showingMedicationForm = false
    }
    
    private func openCreateMealForm() {
        mealFormError = nil
        editingMealId = nil
        mealName = "Sarapan Pagi"
        mealTimeDate = parseTimeStringToDate("07:00")
        mealScheduledDate = selectedCalendarDate
        mealRepeatDays = [1, 2, 3, 4, 5, 6, 7]
        mealReminderEnabled = true
        mealMenuRecommendation = ""
        mealNotes = ""
        showingMealForm = true
    }
    
    private func openEditMealForm(_ meal: MealSchedule) {
        mealFormError = nil
        editingMealId = meal.id
        mealName = meal.mealName
        mealTimeDate = parseTimeStringToDate(meal.timeString)
        mealScheduledDate = meal.scheduledDate
        mealRepeatDays = Set(meal.repeatDays)
        mealReminderEnabled = meal.reminderEnabled
        mealMenuRecommendation = meal.menuRecommendation
        mealNotes = meal.notes
        showingMealForm = true
    }
    
    private func saveMealForm() {
        let trimmedName = mealName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedMenu = mealMenuRecommendation.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            mealFormError = "Nama waktu makan wajib diisi (contoh: Sarapan Pagi atau Makan Siang)."
            appState.showFeedback(
                type: .error,
                title: "Data Jadwal Makan Belum Lengkap",
                message: "Mohon isi nama waktu makan terlebih dahulu."
            )
            return
        }
        guard !trimmedMenu.isEmpty else {
            mealFormError = "Menu makanan atau minuman wajib diisi agar pengasuh dan lansia memiliki panduan."
            appState.showFeedback(
                type: .error,
                title: "Menu Makan Belum Diisi",
                message: "Mohon isi rekomendasi menu makanan atau minuman."
            )
            return
        }
        mealFormError = nil
        let formattedTime = formatTimeDateToString(mealTimeDate)
        let sortedDays = Array(mealRepeatDays).sorted()
        
        if let editId = editingMealId {
            appState.updateMealSchedule(
                id: editId,
                mealName: trimmedName,
                timeString: formattedTime,
                menuRecommendation: trimmedMenu,
                notes: mealNotes,
                scheduledDate: mealScheduledDate,
                repeatDays: sortedDays,
                reminderEnabled: mealReminderEnabled
            )
        } else {
            appState.addMealSchedule(
                mealName: trimmedName,
                timeString: formattedTime,
                menuRecommendation: trimmedMenu,
                notes: mealNotes,
                scheduledDate: mealScheduledDate,
                repeatDays: sortedDays,
                reminderEnabled: mealReminderEnabled
            )
        }
        showingMealForm = false
    }
    
    // MARK: - Medical ID, Elderly Data, Allergies, Conditions & Backup Contacts CRUD Form Sheets
    
    private var hospitalAndProfileFormSheet: some View {
        NavigationStack {
            Form {
                if let error = hospitalProfileFormError {
                    Section {
                        EloraInlineFormMessageView(message: error, isError: true)
                    }
                }
                
                Section("Identitas Lengkap Lansia") {
                    TextField("Nama Lengkap Lansia", text: $editElderlyFullName)
                    TextField("Nama Panggilan", text: $editElderlyNickname)
                    DatePicker("Tanggal Lahir", selection: $editElderlyBirthDate, displayedComponents: [.date])
                    Picker("Jenis Kelamin", selection: $editElderlyGender) {
                        Text("Belum Diisi").tag("")
                        Text("Laki-laki").tag("male")
                        Text("Perempuan").tag("female")
                    }
                    TextField("Nomor Telepon Lansia", text: $editElderlyPhone)
                        #if !os(watchOS)
                        .keyboardType(.phonePad)
                        #endif
                    TextField("Hubungan Keluarga (mis. Ayah / Ibu)", text: $editElderlyRelationship)
                }
                
                Section("Golongan Darah & Rumah Sakit Rujukan Biasa") {
                    Picker("Golongan Darah", selection: $editBloodType) {
                        Text("Belum Diisi").tag("")
                        ForEach(["O+", "O-", "A+", "A-", "B+", "B-", "AB+", "AB-"], id: \.self) { bt in
                            Text(bt).tag(bt)
                        }
                    }
                    TextField("Nama Rumah Sakit Biasa / Rujukan", text: $editPreferredHospital)
                    TextField("Nomor Telepon RS / IGD", text: $editPreferredHospitalPhone)
                        #if !os(watchOS)
                        .keyboardType(.phonePad)
                        #endif
                    TextField("Alamat / Unit Layanan RS", text: $editPreferredHospitalAddress)
                }
                
                Section("Dokter, Asuransi & Catatan Medis Darurat") {
                    TextField("Dokter Penanggung Jawab", text: $editPrimaryDoctor)
                    TextField("Nomor BPJS / Asuransi Kesehatan", text: $editInsuranceNumber)
                    TextField("Catatan Penting Saat Darurat", text: $editCriticalNotes, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .eloraKeyboardDismissToolbar()
            .navigationTitle("Edit Data & RS Lansia")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") {
                        hospitalProfileFormError = nil
                        showingHospitalAndProfileForm = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Simpan") {
                        saveHospitalAndProfileForm()
                    }
                    .bold()
                }
            }
        }
    }
    
    private var allergyFormSheet: some View {
        NavigationStack {
            Form {
                if let error = allergyFormError {
                    Section {
                        EloraInlineFormMessageView(message: error, isError: true)
                    }
                }
                
                Section("Detail Alergi Lansia") {
                    TextField("Zat / Obat / Makanan Pemicu Alergi", text: $allergySubstance)
                    TextField("Gejala / Reaksi Alergi (mis. Sesak napas, Ruam)", text: $allergyReaction)
                    Picker("Tingkat Keparahan", selection: $allergySeverity) {
                        Text("Tinggi / Kritis").tag("Tinggi")
                        Text("Sedang").tag("Sedang")
                        Text("Ringan").tag("Ringan")
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .eloraKeyboardDismissToolbar()
            .navigationTitle(editingAllergyId == nil ? "Tambah Alergi Lansia" : "Edit Alergi Lansia")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") {
                        allergyFormError = nil
                        showingAllergyForm = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Simpan") {
                        saveAllergyForm()
                    }
                    .bold()
                }
            }
        }
    }
    
    private var conditionFormSheet: some View {
        NavigationStack {
            Form {
                if let error = conditionFormError {
                    Section {
                        EloraInlineFormMessageView(message: error, isError: true)
                    }
                }
                
                Section("Riwayat Penyakit / Kondisi Medis") {
                    TextField("Nama Kondisi Medis (mis. Hipertensi / Diabetes)", text: $conditionName)
                    TextField("Catatan Dokter / Terapi Rutin", text: $conditionNotes, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .eloraKeyboardDismissToolbar()
            .navigationTitle(editingConditionId == nil ? "Tambah Kondisi Medis" : "Edit Kondisi Medis")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") {
                        conditionFormError = nil
                        showingConditionForm = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Simpan") {
                        saveConditionForm()
                    }
                    .bold()
                }
            }
        }
    }
    
    private var backupContactFormSheet: some View {
        NavigationStack {
            Form {
                if let error = backupContactFormError {
                    Section {
                        EloraInlineFormMessageView(message: error, isError: true)
                    }
                }
                
                Section("Kategori Kontak Cadangan") {
                    Picker("Jenis Kontak", selection: $backupContactCategory) {
                        ForEach(BackupContactCategory.allCases) { cat in
                            Text(cat.displayTitle).tag(cat)
                        }
                    }
                    .onChange(of: backupContactCategory) { _, newValue in
                        if editingBackupContactId == nil {
                            backupContactEscalationOrder = newValue.defaultEscalationTier
                        }
                    }
                }
                
                Section("Identitas & Nomor Telepon") {
                    TextField(
                        backupContactCategory == .hospital
                        ? "Nama Rumah Sakit / IGD / Klinik"
                        : "Nama Tetangga / Kerabat Cadangan",
                        text: $backupContactName
                    )
                    TextField("Nomor Telepon / WhatsApp / IGD", text: $backupContactPhone)
                        #if !os(watchOS)
                        .keyboardType(.phonePad)
                        #endif
                    TextField(
                        backupContactCategory == .hospital
                        ? "Keterangan Layanan (mis. IGD 24 Jam & Ambulans)"
                        : "Hubungan (mis. Tetangga Sebelah / Ketua RT)",
                        text: $backupContactRelationNote
                    )
                    TextField("Alamat / Nomor Rumah / Lokasi", text: $backupContactAddress)
                    Stepper("Urutan Eskalasi Darurat: Tier \(backupContactEscalationOrder)", value: $backupContactEscalationOrder, in: 2...5)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .eloraKeyboardDismissToolbar()
            .navigationTitle(editingBackupContactId == nil ? "Tambah Kontak Cadangan" : "Edit Kontak Cadangan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") {
                        backupContactFormError = nil
                        showingBackupContactForm = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Simpan") {
                        saveBackupContactForm()
                    }
                    .bold()
                }
            }
        }
    }
    
    private func openHospitalAndProfileEditor() {
        hospitalProfileFormError = nil
        let elderly = appState.currentElderly
        editElderlyFullName = elderly?.fullName ?? appState.medicalID.fullName
        editElderlyNickname = elderly?.nickname ?? ""
        editElderlyBirthDate = elderly?.dateOfBirth ?? appState.medicalID.dateOfBirth
        let g = (elderly?.gender ?? "").lowercased()
        if g == "laki-laki" || g == "male" {
            editElderlyGender = "male"
        } else if g == "perempuan" || g == "female" {
            editElderlyGender = "female"
        } else {
            editElderlyGender = ""
        }
        editElderlyPhone = elderly?.phone ?? ""
        editElderlyRelationship = elderly?.relationship ?? ""
        editBloodType = appState.medicalID.bloodType == "-" ? "" : appState.medicalID.bloodType
        editPreferredHospital = appState.medicalID.preferredHospital == "-" ? "" : appState.medicalID.preferredHospital
        editPreferredHospitalPhone = appState.medicalID.preferredHospitalPhone
        editPreferredHospitalAddress = appState.medicalID.preferredHospitalAddress
        editPrimaryDoctor = appState.medicalID.primaryDoctorName
        editInsuranceNumber = appState.medicalID.insuranceOrBPJSNumber
        editCriticalNotes = appState.medicalID.criticalNotes
        showingHospitalAndProfileForm = true
    }
    
    private func saveHospitalAndProfileForm() {
        let finalName = editElderlyFullName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !finalName.isEmpty else {
            hospitalProfileFormError = "Nama lengkap lansia wajib diisi."
            appState.showFeedback(
                type: .error,
                title: "Data Belum Lengkap",
                message: "Nama lengkap lansia wajib diisi sebelum menyimpan."
            )
            return
        }
        let trimmedPhone = editElderlyPhone.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedPhone.isEmpty && trimmedPhone.filter(\.isNumber).count < 8 {
            hospitalProfileFormError = "Nomor telepon lansia sebaiknya minimal 8 digit angka yang valid."
            return
        }
        let trimmedHospPhone = editPreferredHospitalPhone.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedHospPhone.isEmpty && trimmedHospPhone.filter(\.isNumber).count < 3 {
            hospitalProfileFormError = "Nomor telepon rumah sakit atau IGD tidak valid."
            return
        }
        hospitalProfileFormError = nil
        let finalHosp = editPreferredHospital.trimmingCharacters(in: .whitespacesAndNewlines)
        appState.updateElderlyProfile(
            fullName: finalName,
            nickname: editElderlyNickname.trimmingCharacters(in: .whitespacesAndNewlines),
            dateOfBirth: editElderlyBirthDate,
            gender: editElderlyGender,
            phone: trimmedPhone,
            relationship: editElderlyRelationship,
            timezone: appState.currentElderly?.timezone ?? "",
            bloodType: editBloodType,
            preferredHospital: finalHosp,
            preferredHospitalPhone: trimmedHospPhone,
            preferredHospitalAddress: editPreferredHospitalAddress,
            criticalNotes: editCriticalNotes,
            primaryDoctorName: editPrimaryDoctor,
            insuranceOrBPJSNumber: editInsuranceNumber
        )
        showingHospitalAndProfileForm = false
    }
    
    private func openCreateAllergyForm() {
        allergyFormError = nil
        editingAllergyId = nil
        allergySubstance = ""
        allergyReaction = ""
        allergySeverity = "Tinggi"
        showingAllergyForm = true
    }
    
    private func openEditAllergyForm(_ item: MedicalAllergyItem) {
        allergyFormError = nil
        editingAllergyId = item.id
        allergySubstance = item.substance
        allergyReaction = item.reaction
        allergySeverity = item.severityNote.isEmpty ? "Tinggi" : item.severityNote
        showingAllergyForm = true
    }
    
    private func saveAllergyForm() {
        let trimmed = allergySubstance.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            allergyFormError = "Nama zat, obat, atau makanan pemicu alergi wajib diisi."
            appState.showFeedback(
                type: .error,
                title: "Data Alergi Belum Lengkap",
                message: "Mohon isi nama pemicu alergi sebelum menyimpan."
            )
            return
        }
        allergyFormError = nil
        if let editId = editingAllergyId {
            appState.updateMedicalAllergy(
                id: editId,
                substance: trimmed,
                reaction: allergyReaction,
                severityNote: allergySeverity
            )
        } else {
            appState.addMedicalAllergy(
                substance: trimmed,
                reaction: allergyReaction,
                severityNote: allergySeverity
            )
        }
        showingAllergyForm = false
    }
    
    private func openCreateConditionForm() {
        conditionFormError = nil
        editingConditionId = nil
        conditionName = ""
        conditionNotes = ""
        showingConditionForm = true
    }
    
    private func openEditConditionForm(_ item: MedicalConditionItem) {
        conditionFormError = nil
        editingConditionId = item.id
        conditionName = item.name
        conditionNotes = item.notes
        showingConditionForm = true
    }
    
    private func saveConditionForm() {
        let trimmed = conditionName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            conditionFormError = "Nama kondisi medis atau riwayat penyakit wajib diisi."
            appState.showFeedback(
                type: .error,
                title: "Data Kondisi Medis Belum Lengkap",
                message: "Mohon isi nama kondisi medis sebelum menyimpan."
            )
            return
        }
        conditionFormError = nil
        if let editId = editingConditionId {
            appState.updateMedicalCondition(id: editId, name: trimmed, notes: conditionNotes)
        } else {
            appState.addMedicalCondition(name: trimmed, notes: conditionNotes)
        }
        showingConditionForm = false
    }
    
    private func openCreateBackupContactForm() {
        backupContactFormError = nil
        editingBackupContactId = nil
        backupContactName = ""
        backupContactPhone = ""
        backupContactCategory = .neighbor
        backupContactRelationNote = ""
        backupContactAddress = ""
        backupContactEscalationOrder = 3
        showingBackupContactForm = true
    }
    
    private func openEditBackupContactForm(_ item: BackupEmergencyContactItem) {
        backupContactFormError = nil
        editingBackupContactId = item.id
        backupContactName = item.name
        backupContactPhone = item.phone
        backupContactCategory = item.category
        backupContactRelationNote = item.relationshipOrNote
        backupContactAddress = item.addressOrDetail
        backupContactEscalationOrder = item.escalationOrder
        showingBackupContactForm = true
    }
    
    private func saveBackupContactForm() {
        let trimmedName = backupContactName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPhone = backupContactPhone.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            backupContactFormError = "Nama kontak cadangan atau rumah sakit wajib diisi."
            appState.showFeedback(
                type: .error,
                title: "Data Kontak Belum Lengkap",
                message: "Mohon isi nama kontak cadangan terlebih dahulu."
            )
            return
        }
        guard trimmedPhone.filter(\.isNumber).count >= 3 else {
            backupContactFormError = "Nomor telepon darurat wajib diisi agar dapat dihubungi saat keadaan darurat."
            appState.showFeedback(
                type: .error,
                title: "Nomor Telepon Diperlukan",
                message: "Mohon masukkan nomor telepon yang valid untuk kontak ini."
            )
            return
        }
        backupContactFormError = nil
        if let editId = editingBackupContactId {
            appState.updateBackupEmergencyContact(
                id: editId,
                name: trimmedName,
                phone: trimmedPhone,
                category: backupContactCategory,
                relationshipOrNote: backupContactRelationNote,
                addressOrDetail: backupContactAddress,
                escalationOrder: backupContactEscalationOrder
            )
        } else {
            appState.addBackupEmergencyContact(
                name: trimmedName,
                phone: trimmedPhone,
                category: backupContactCategory,
                relationshipOrNote: backupContactRelationNote,
                addressOrDetail: backupContactAddress,
                escalationOrder: backupContactEscalationOrder
            )
        }
        showingBackupContactForm = false
    }
}
