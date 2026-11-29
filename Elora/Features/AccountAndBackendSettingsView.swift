import SwiftUI

#if !os(watchOS)
struct AccountAndBackendSettingsView: View {
    @Bindable var appState: EloraAppState
    @State private var invitationCodeInput = ""
    @State private var invitationCodeFeedback: (message: String, isError: Bool)? = nil
    @State private var isSubmittingInvitation = false
    @State private var watchPairingCodeInput = ""
    @State private var showingDisconnectWatchConfirm = false
    @State private var showingPermissionExplainer: String?
    @State private var showingPairedWatchSheet = false
    @FocusState private var focusedMainField: MainSettingsField?
    
    // Edit Elderly Profile Sheet State
    @State private var showingEditElderlySheet = false
    @State private var editElderlyFormError: String? = nil
    @State private var editFullName = ""
    @State private var editNickname = ""
    @State private var editBirthDate = Date()
    @State private var editGender = ""
    @State private var editPhone = ""
    @State private var editRelationship = ""
    @State private var editTimezone = ""
    @State private var editBloodType = ""
    @State private var editPreferredHospital = ""
    @State private var editPreferredHospitalPhone = ""
    @State private var editPreferredHospitalAddress = ""
    @State private var editPrimaryDoctor = ""
    @State private var editInsuranceNumber = ""
    @State private var editCriticalNotes = ""
    
    // Allergy CRUD Sheet State
    @State private var showingAllergySheet = false
    @State private var allergyFormError: String? = nil
    @State private var editingAllergyId: UUID? = nil
    @State private var allergySubstance = ""
    @State private var allergyReaction = ""
    @State private var allergySeverity = "Tinggi"
    
    // Medical Condition CRUD Sheet State
    @State private var showingConditionSheet = false
    @State private var conditionFormError: String? = nil
    @State private var editingConditionId: UUID? = nil
    @State private var conditionName = ""
    @State private var conditionNotes = ""
    
    // Backup Emergency Contact (Tetangga / Rumah Sakit / Kerabat) CRUD Sheet State
    @State private var showingBackupContactSheet = false
    @State private var backupContactFormError: String? = nil
    @State private var editingBackupContactId: UUID? = nil
    @State private var backupContactName = ""
    @State private var backupContactPhone = ""
    @State private var backupContactCategory: BackupContactCategory = .neighbor
    @State private var backupContactRelationNote = ""
    @State private var backupContactAddress = ""
    @State private var backupContactEscalationOrder = 3
    
    private enum MainSettingsField: Hashable {
        case invitationCode
    }
    
    private var resolvedElderlyProfile: ElderlyProfile {
        if let elderly = appState.currentElderly {
            return elderly
        }
        if let first = appState.elderlyProfiles.first {
            return first
        }
        let fallbackName = appState.medicalID.fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Opa Sudirman"
            : appState.medicalID.fullName
        return ElderlyProfile(
            id: UUID(),
            serverCareRecipientId: appState.apiConfig.careRecipientId,
            fullName: fallbackName,
            nickname: "",
            dateOfBirth: appState.medicalID.dateOfBirth,
            gender: "Laki-laki",
            phone: "+62 812-8899-7766",
            timezone: "Asia/Jakarta",
            status: "active",
            relationship: appState.activeCaregiverSlot == 2 ? appState.user2Relationship : appState.user1Relationship,
            avatarSymbol: "person.crop.circle.fill",
            consentGrantedAt: Date(),
            consentSummary: [
                "Tombol SOS & Butuh Bantuan dari Apple Watch",
                "Deteksi Jantung, SpO2 & Jatuh Otomatis",
                "Lokasi GPS & Area Aman (Safe Zone)",
                "Kartu Medis Darurat Digital"
            ],
            pairingMode: .familySetupUnvalidated
        )
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                EloraTheme.background.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 20) {
                        caregiverProfileCard
                        
                        elderlyConsentCard(resolvedElderlyProfile)
                        
                        elderlyAllergiesAndConditionsCRUDCard
                        
                        backupEmergencyContactsCRUDCard
                        
                        PairedAppleWatchSettingsCard(
                            appState: appState,
                            watchPairingCodeInput: $watchPairingCodeInput,
                            showingPairedWatchSheet: $showingPairedWatchSheet,
                            showingDisconnectWatchConfirm: $showingDisconnectWatchConfirm
                        )
                        
                        serverSyncCard
                        
                        systemPermissionsCard
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .onAppear {
                appState.ensureValidUserAndElderlyProfileLoaded()
            }
            .eloraKeyboardDismissToolbar()
            .navigationTitle("Profil")
            .navigationBarTitleDisplayMode(.inline)
            .eloraPageHeaderLogo(subtitle: "Profil")
            .sheet(isPresented: $showingPairedWatchSheet) {
                NavigationStack {
                    EloraWatchSimulatorView(appState: appState)
                        .navigationTitle("Apple Watch Lansia")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("Tutup") {
                                    showingPairedWatchSheet = false
                                }
                            }
                        }
                }
            }
            .sheet(isPresented: $showingEditElderlySheet) {
                editElderlyProfileSheet
            }
            .sheet(isPresented: $showingAllergySheet) {
                allergyFormSheet
            }
            .sheet(isPresented: $showingConditionSheet) {
                conditionFormSheet
            }
            .sheet(isPresented: $showingBackupContactSheet) {
                backupContactFormSheet
            }
            .alert("Putuskan Koneksi Apple Watch?", isPresented: $showingDisconnectWatchConfirm) {
                Button("Batal", role: .cancel) {}
                Button("Putuskan Koneksi", role: .destructive) {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        appState.disconnectAppleWatch()
                        watchPairingCodeInput = ""
                    }
                }
            } message: {
                Text("Apple Watch lansia akan terputus dan menampilkan kode baru hingga disambungkan kembali.")
            }
            .alert("Izin Akses", isPresented: Binding(
                get: { showingPermissionExplainer != nil },
                set: { if !$0 { showingPermissionExplainer = nil } }
            )) {
                Button("Batal", role: .cancel) {
                    showingPermissionExplainer = nil
                }
                Button("Izinkan") {
                    appState.currentUser.locationAuthorized = true
                    appState.currentUser.healthKitAuthorized = true
                    showingPermissionExplainer = nil
                    Task { await appState.refreshAllData() }
                }
            } message: {
                Text(showingPermissionExplainer ?? "")
            }
        }
    }
    
    private var caregiverProfileCard: some View {
        let u1Name = appState.user1Name.isEmpty ? "Budi Santoso" : appState.user1Name
        let u2Name = appState.user2Name
        let resolvedName = appState.currentUser.fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? (appState.activeCaregiverSlot == 2 && !u2Name.isEmpty ? u2Name : u1Name)
            : appState.currentUser.fullName
        let resolvedEmail = appState.currentUser.email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? (appState.activeCaregiverSlot == 2 ? appState.user2Email : appState.user1Email)
            : appState.currentUser.email
        let resolvedPhone = appState.currentUser.phone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? (appState.activeCaregiverSlot == 2 ? appState.user2Phone : appState.user1Phone)
            : appState.currentUser.phone
        
        return VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                Image(systemName: "person.crop.circle.fill")
                    .font(.system(size: 52))
                    .foregroundStyle(EloraTheme.primary)
                
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 8) {
                        Text(resolvedName)
                            .font(.title3.bold())
                        Text(appState.activeCaregiverSlot == 2 ? "Pendamping Keluarga" : "Pendamping Utama")
                            .font(.caption2.bold())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(EloraTheme.primary.opacity(0.14))
                            .foregroundStyle(EloraTheme.primary)
                            .clipShape(Capsule())
                    }
                    Text(resolvedEmail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if !resolvedPhone.isEmpty {
                        Text("\(resolvedPhone) • Eskalasi #\(appState.currentUser.escalationOrder)")
                            .font(.caption.bold())
                            .foregroundStyle(EloraTheme.primary)
                    } else {
                        Text("Urutan Eskalasi #\(appState.currentUser.escalationOrder)")
                            .font(.caption.bold())
                            .foregroundStyle(EloraTheme.primary)
                    }
                }
                Spacer()
            }
            
            Divider()
            
            // Info Keluarga • Kode Undangan
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Info Keluarga • Kode Undangan", systemImage: "ticket.fill")
                        .font(.subheadline.bold())
                        .foregroundStyle(EloraTheme.primary)
                    Spacer()
                    Text("Acak")
                        .font(.caption2.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(EloraTheme.primarySoft)
                        .foregroundStyle(EloraTheme.primary)
                        .clipShape(Capsule())
                }
                
                Text("Bagikan kode ini ke anggota keluarga yang memilih 'Sudah Punya Lansia' saat mendaftar.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                
                HStack(spacing: 10) {
                    Text(appState.familyInvitationCode)
                        .font(.system(.headline, design: .monospaced).weight(.heavy))
                        .foregroundStyle(EloraTheme.primary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(EloraTheme.cardBorder, lineWidth: 1)
                        )
                    
                    Button {
                        #if canImport(UIKit) && !os(watchOS)
                        UIPasteboard.general.string = appState.familyInvitationCode
                        #endif
                        appState.showFeedback(
                            type: .success,
                            title: "Kode Disalin",
                            message: "Kode \(appState.familyInvitationCode) siap dibagikan."
                        )
                    } label: {
                        Label("Salin", systemImage: "doc.on.doc.fill")
                            .font(.caption.bold())
                            .padding(.horizontal, 12)
                            .padding(.vertical, 11)
                            .background(EloraTheme.primary)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    
                    Button {
                        appState.regenerateFamilyInvitationCode(showToast: true)
                    } label: {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.caption.bold())
                            .padding(11)
                            .background(Color.white)
                            .foregroundStyle(EloraTheme.primary)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(EloraTheme.primary.opacity(0.35), lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(14)
            .background(EloraTheme.primarySoft.opacity(0.55))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            
            // Keluarga Terhubung
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Keluarga Terhubung", systemImage: "person.2.wave.2.fill")
                        .font(.subheadline.bold())
                        .foregroundStyle(EloraTheme.primary)
                    Spacer()
                    Text(appState.hasConnectedSecondCaregiver ? "1 Keluarga Terhubung" : "Belum Ada")
                        .font(.caption2.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(appState.hasConnectedSecondCaregiver ? Color.green.opacity(0.14) : Color.secondary.opacity(0.14))
                        .foregroundStyle(appState.hasConnectedSecondCaregiver ? .green : .secondary)
                        .clipShape(Capsule())
                }
                
                if appState.hasConnectedSecondCaregiver {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Urutan #1 • Utama")
                                .font(.caption2.bold())
                                .foregroundStyle(EloraTheme.primary)
                            Text(u1Name)
                                .font(.subheadline.bold())
                                .lineLimit(1)
                            Text(appState.isWatchPaired ? "Tersambung Watch" : "Pendamping Utama")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(EloraTheme.cardBorder, lineWidth: 1)
                        )
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Urutan #2 • Siaga")
                                .font(.caption2.bold())
                                .foregroundStyle(EloraTheme.primary)
                            Text(u2Name)
                                .font(.subheadline.bold())
                                .lineLimit(1)
                            Text(appState.isWatchPaired ? "Tersambung Watch" : "Pendamping Keluarga")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(EloraTheme.cardBorder, lineWidth: 1)
                        )
                    }
                } else {
                    HStack(spacing: 10) {
                        Image(systemName: "person.badge.plus")
                            .font(.title3)
                            .foregroundStyle(EloraTheme.primary)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Belum Ada Keluarga Terhubung")
                                .font(.caption.bold())
                                .foregroundStyle(.primary)
                            Text("Bagikan kode undangan keluarga di atas agar anggota keluarga lain dapat bergabung mendampingi lansia.")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(EloraTheme.cardBorder, lineWidth: 1)
                    )
                }
            }
            .padding(14)
            .background(EloraTheme.primarySoft.opacity(0.38))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            
            // Input Kode Undangan Keluarga
            DisclosureGroup("Punya Kode Undangan Keluarga?") {
                VStack(alignment: .leading, spacing: 10) {
                    TextField("Masukkan kode undangan dari info keluarga", text: $invitationCodeInput)
                        .focused($focusedMainField, equals: .invitationCode)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .submitLabel(.go)
                        .onSubmit {
                            submitInvitationCode()
                        }
                        .padding(12)
                        .background(EloraTheme.primarySoft.opacity(0.6))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    
                    if let feedback = invitationCodeFeedback {
                        EloraInlineFormMessageView(message: feedback.message, isError: feedback.isError)
                    }
                    
                    Button {
                        submitInvitationCode()
                    } label: {
                        HStack(spacing: 8) {
                            if isSubmittingInvitation {
                                ProgressView()
                                    .tint(.white)
                            }
                            Text("Hubungkan Kode")
                                .font(.caption.bold())
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(EloraTheme.primary)
                    .disabled(isSubmittingInvitation)
                }
                .padding(.top, 10)
            }
            .font(.caption.bold())
            .foregroundStyle(EloraTheme.primary)
        }
        .eloraCard()
    }
    
    private func submitInvitationCode() {
        focusedMainField = nil
        guard !isSubmittingInvitation else { return }
        isSubmittingInvitation = true
        Task {
            let result = await appState.acceptCaregiverInvitationCode(invitationCodeInput)
            invitationCodeFeedback = (result.message, !result.success)
            if result.success {
                invitationCodeInput = ""
            }
            isSubmittingInvitation = false
        }
    }
    
    private func elderlyConsentCard(_ elderly: ElderlyProfile) -> some View {
        let genderText: String = {
            let g = elderly.gender.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if g.isEmpty { return "Belum diisi" }
            if g == "female" || g == "perempuan" { return "Perempuan" }
            return "Laki-laki"
        }()
        let ageSuffix = (elderly.age > 0 && !appState.keepElderlyProfileFieldsEmptyUntilEdited) ? " (\(elderly.age) thn)" : ""
        let bloodText = (appState.medicalID.bloodType.isEmpty || appState.medicalID.bloodType == "-") ? "Belum diisi" : appState.medicalID.bloodType
        let hospText = (appState.medicalID.preferredHospital.isEmpty || appState.medicalID.preferredHospital == "-") ? "Belum diisi" : appState.medicalID.preferredHospital
        
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Profil & Data Lansia", systemImage: "person.text.rectangle.fill")
                    .font(.headline)
                    .foregroundStyle(EloraTheme.primary)
                Spacer()
                Button {
                    openEditElderlySheet(elderly)
                } label: {
                    Label("Edit", systemImage: "pencil.circle.fill")
                        .font(.caption.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(EloraTheme.primary)
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            
            VStack(spacing: 10) {
                LabeledContent("Nama Lengkap", value: "\(elderly.fullName)\(ageSuffix)")
                LabeledContent("Panggilan", value: elderly.nickname.isEmpty ? "Belum diisi" : elderly.nickname)
                LabeledContent("Tanggal Lahir", value: appState.keepElderlyProfileFieldsEmptyUntilEdited ? "Belum diisi" : elderly.dateOfBirth.formatted(date: .abbreviated, time: .omitted))
                LabeledContent("Jenis Kelamin", value: genderText)
                LabeledContent("Telepon", value: elderly.phone.isEmpty ? "Belum diisi" : elderly.phone)
                LabeledContent("Hubungan", value: elderly.relationship.isEmpty ? "Belum diisi" : elderly.relationship)
                LabeledContent("Golongan Darah", value: bloodText)
                LabeledContent("RS Rujukan", value: hospText)
                if !appState.medicalID.primaryDoctorName.isEmpty {
                    LabeledContent("Dokter Utama", value: appState.medicalID.primaryDoctorName)
                }
                if !appState.medicalID.insuranceOrBPJSNumber.isEmpty {
                    LabeledContent("BPJS / Asuransi", value: appState.medicalID.insuranceOrBPJSNumber)
                }
            }
            .font(.subheadline)
        }
        .eloraCard()
    }
    
    private var editElderlyProfileSheet: some View {
        NavigationStack {
            Form {
                if let error = editElderlyFormError {
                    Section {
                        EloraInlineFormMessageView(message: error, isError: true)
                    }
                }
                
                Section("Identitas Lansia") {
                    TextField("Nama Lengkap Lansia (Wajib)", text: $editFullName)
                    TextField("Nama Panggilan (Opsional)", text: $editNickname)
                    DatePicker("Tanggal Lahir", selection: $editBirthDate, displayedComponents: [.date])
                    Picker("Jenis Kelamin", selection: $editGender) {
                        Text("Belum Diisi").tag("")
                        Text("Laki-laki").tag("male")
                        Text("Perempuan").tag("female")
                    }
                    TextField("Nomor Telepon Lansia (Opsional)", text: $editPhone)
                        .keyboardType(.phonePad)
                }
                
                Section("Relasi Keluarga & RS Rujukan") {
                    TextField("Hubungan Keluarga (mis. Ayah / Ibu)", text: $editRelationship)
                    Picker("Golongan Darah", selection: $editBloodType) {
                        Text("Belum Diisi").tag("")
                        ForEach(["O+", "O-", "A+", "A-", "B+", "B-", "AB+", "AB-"], id: \.self) { bt in
                            Text(bt).tag(bt)
                        }
                    }
                    TextField("Nama Rumah Sakit Rujukan", text: $editPreferredHospital)
                    TextField("Nomor Telepon RS / IGD", text: $editPreferredHospitalPhone)
                        .keyboardType(.phonePad)
                    TextField("Alamat RS", text: $editPreferredHospitalAddress)
                    Picker("Zona Waktu", selection: $editTimezone) {
                        Text("Belum Diisi").tag("")
                        Text("WIB (Asia/Jakarta)").tag("Asia/Jakarta")
                        Text("WITA (Asia/Makassar)").tag("Asia/Makassar")
                        Text("WIT (Asia/Jayapura)").tag("Asia/Jayapura")
                    }
                }
                
                Section("Dokter, Asuransi & Catatan Darurat") {
                    TextField("Dokter Penanggung Jawab", text: $editPrimaryDoctor)
                    TextField("Nomor BPJS / Asuransi", text: $editInsuranceNumber)
                    TextField("Catatan Penting Saat Darurat", text: $editCriticalNotes, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .eloraKeyboardDismissToolbar()
            .navigationTitle("Edit Data Lansia")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") {
                        editElderlyFormError = nil
                        showingEditElderlySheet = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Simpan") {
                        let trimmedName = editFullName.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmedName.isEmpty else {
                            editElderlyFormError = "Nama lengkap lansia wajib diisi."
                            appState.showFeedback(
                                type: .error,
                                title: "Data Belum Lengkap",
                                message: "Nama lengkap lansia wajib diisi sebelum menyimpan."
                            )
                            return
                        }
                        let trimmedPhone = editPhone.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmedPhone.isEmpty && trimmedPhone.filter(\.isNumber).count < 8 {
                            editElderlyFormError = "Nomor telepon lansia minimal 8 digit angka."
                            return
                        }
                        let trimmedHospPhone = editPreferredHospitalPhone.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmedHospPhone.isEmpty && trimmedHospPhone.filter(\.isNumber).count < 3 {
                            editElderlyFormError = "Nomor telepon rumah sakit tidak valid."
                            return
                        }
                        editElderlyFormError = nil
                        appState.updateElderlyProfile(
                            fullName: trimmedName,
                            nickname: editNickname,
                            dateOfBirth: editBirthDate,
                            gender: editGender,
                            phone: trimmedPhone,
                            relationship: editRelationship,
                            timezone: editTimezone,
                            bloodType: editBloodType,
                            preferredHospital: editPreferredHospital,
                            preferredHospitalPhone: trimmedHospPhone,
                            preferredHospitalAddress: editPreferredHospitalAddress,
                            criticalNotes: editCriticalNotes,
                            primaryDoctorName: editPrimaryDoctor,
                            insuranceOrBPJSNumber: editInsuranceNumber
                        )
                        showingEditElderlySheet = false
                    }
                    .bold()
                }
            }
        }
    }
    
    private func openEditElderlySheet(_ elderly: ElderlyProfile) {
        editElderlyFormError = nil
        editFullName = elderly.fullName
        editNickname = elderly.nickname
        editBirthDate = elderly.dateOfBirth
        let g = elderly.gender.lowercased()
        if g == "laki-laki" || g == "male" {
            editGender = "male"
        } else if g == "perempuan" || g == "female" {
            editGender = "female"
        } else {
            editGender = ""
        }
        editPhone = elderly.phone
        editRelationship = elderly.relationship
        editTimezone = elderly.timezone
        editBloodType = appState.medicalID.bloodType == "-" ? "" : appState.medicalID.bloodType
        editPreferredHospital = appState.medicalID.preferredHospital == "-" ? "" : appState.medicalID.preferredHospital
        editPreferredHospitalPhone = appState.medicalID.preferredHospitalPhone
        editPreferredHospitalAddress = appState.medicalID.preferredHospitalAddress
        editPrimaryDoctor = appState.medicalID.primaryDoctorName
        editInsuranceNumber = appState.medicalID.insuranceOrBPJSNumber
        editCriticalNotes = appState.medicalID.criticalNotes
        showingEditElderlySheet = true
    }
    
    // MARK: - CRUD Alergi & Riwayat Kondisi Medis Lansia
    
    private var elderlyAllergiesAndConditionsCRUDCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Alergi & Riwayat Medis", systemImage: "allergens.fill")
                .font(.headline)
                .foregroundStyle(EloraTheme.primary)
            
            // Bagian Alergi
            HStack {
                Text("Alergi (\(appState.medicalID.allergyItems.count))")
                    .font(.subheadline.bold())
                    .foregroundStyle(.red)
                Spacer()
                Button {
                    allergyFormError = nil
                    editingAllergyId = nil
                    allergySubstance = ""
                    allergyReaction = ""
                    allergySeverity = "Tinggi"
                    showingAllergySheet = true
                } label: {
                    Label("Tambah", systemImage: "plus.circle.fill")
                        .font(.caption.bold())
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(Color.red)
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            
            if appState.medicalID.allergyItems.isEmpty {
                Text("Belum ada alergi tercatat.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(appState.medicalID.allergyItems) { item in
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(item.substance) (\(item.severityNote))")
                                .font(.caption.bold())
                            if !item.reaction.isEmpty {
                                Text(item.reaction)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        Button {
                            allergyFormError = nil
                            editingAllergyId = item.id
                            allergySubstance = item.substance
                            allergyReaction = item.reaction
                            allergySeverity = item.severityNote
                            showingAllergySheet = true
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
                    .padding(12)
                    .background(Color.red.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
            
            Divider()
            
            // Bagian Kondisi Medis
            HStack {
                Text("Riwayat Medis (\(appState.medicalID.conditionItems.count))")
                    .font(.subheadline.bold())
                    .foregroundStyle(EloraTheme.primary)
                Spacer()
                Button {
                    conditionFormError = nil
                    editingConditionId = nil
                    conditionName = ""
                    conditionNotes = ""
                    showingConditionSheet = true
                } label: {
                    Label("Tambah", systemImage: "plus.circle.fill")
                        .font(.caption.bold())
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(EloraTheme.primary)
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            
            if appState.medicalID.conditionItems.isEmpty {
                Text("Belum ada riwayat medis tercatat.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(appState.medicalID.conditionItems) { item in
                    HStack(spacing: 10) {
                        Image(systemName: "stethoscope.circle.fill")
                            .foregroundStyle(EloraTheme.primary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.name)
                                .font(.caption.bold())
                            if !item.notes.isEmpty {
                                Text(item.notes)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        Button {
                            conditionFormError = nil
                            editingConditionId = item.id
                            conditionName = item.name
                            conditionNotes = item.notes
                            showingConditionSheet = true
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
                    .padding(12)
                    .background(EloraTheme.primarySoft.opacity(0.6))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
        .eloraCard()
    }
    
    // MARK: - CRUD Kontak Cadangan (Tetangga, Rumah Sakit, Kerabat)
    
    private var backupEmergencyContactsCRUDCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Kontak Cadangan Darurat", systemImage: "person.2.wave.2.fill")
                    .font(.headline)
                    .foregroundStyle(EloraTheme.primary)
                Spacer()
                Button {
                    backupContactFormError = nil
                    editingBackupContactId = nil
                    backupContactName = ""
                    backupContactPhone = ""
                    backupContactCategory = .neighbor
                    backupContactRelationNote = ""
                    backupContactAddress = ""
                    backupContactEscalationOrder = 3
                    showingBackupContactSheet = true
                } label: {
                    Label("Tambah", systemImage: "plus.circle.fill")
                        .font(.caption.bold())
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(EloraTheme.primary)
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            
            if appState.medicalID.backupContacts.isEmpty {
                Text("Tambahkan kontak tetangga atau RS rujukan untuk eskalasi darurat.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(appState.medicalID.backupContacts) { contact in
                    HStack(alignment: .center, spacing: 10) {
                        Image(systemName: contact.category.icon)
                            .foregroundStyle(contact.category == .hospital ? .red : EloraTheme.primary)
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(contact.name)
                                    .font(.caption.bold())
                                Text(contact.category.shortBadge)
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(contact.category == .hospital ? Color.red.opacity(0.12) : EloraTheme.primarySoft)
                                    .foregroundStyle(contact.category == .hospital ? .red : EloraTheme.primary)
                                    .clipShape(Capsule())
                            }
                            Text("\(contact.phone) • Eskalasi #\(contact.escalationOrder)")
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            backupContactFormError = nil
                            editingBackupContactId = contact.id
                            backupContactName = contact.name
                            backupContactPhone = contact.phone
                            backupContactCategory = contact.category
                            backupContactRelationNote = contact.relationshipOrNote
                            backupContactAddress = contact.addressOrDetail
                            backupContactEscalationOrder = contact.escalationOrder
                            showingBackupContactSheet = true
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
                    .padding(12)
                    .background(EloraTheme.primarySoft.opacity(0.5))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
        .eloraCard()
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
                    TextField("Gejala / Reaksi Alergi", text: $allergyReaction)
                    Picker("Tingkat Keparahan", selection: $allergySeverity) {
                        Text("Tinggi / Kritis").tag("Tinggi")
                        Text("Sedang").tag("Sedang")
                        Text("Ringan").tag("Ringan")
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .eloraKeyboardDismissToolbar()
            .navigationTitle(editingAllergyId == nil ? "Tambah Alergi" : "Edit Alergi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") {
                        allergyFormError = nil
                        showingAllergySheet = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Simpan") {
                        let trimmed = allergySubstance.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else {
                            allergyFormError = "Nama zat, obat, atau makanan pemicu alergi wajib diisi."
                            return
                        }
                        allergyFormError = nil
                        if let editId = editingAllergyId {
                            appState.updateMedicalAllergy(id: editId, substance: trimmed, reaction: allergyReaction, severityNote: allergySeverity)
                        } else {
                            appState.addMedicalAllergy(substance: trimmed, reaction: allergyReaction, severityNote: allergySeverity)
                        }
                        showingAllergySheet = false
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
                    TextField("Nama Kondisi Medis", text: $conditionName)
                    TextField("Catatan Dokter / Terapi", text: $conditionNotes, axis: .vertical)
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
                        showingConditionSheet = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Simpan") {
                        let trimmed = conditionName.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else {
                            conditionFormError = "Nama kondisi medis wajib diisi."
                            return
                        }
                        conditionFormError = nil
                        if let editId = editingConditionId {
                            appState.updateMedicalCondition(id: editId, name: trimmed, notes: conditionNotes)
                        } else {
                            appState.addMedicalCondition(name: trimmed, notes: conditionNotes)
                        }
                        showingConditionSheet = false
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
                        .keyboardType(.phonePad)
                    TextField(
                        backupContactCategory == .hospital
                        ? "Keterangan Layanan (mis. IGD 24 Jam)"
                        : "Hubungan (mis. Tetangga Sebelah)",
                        text: $backupContactRelationNote
                    )
                    TextField("Alamat / Lokasi", text: $backupContactAddress)
                    Stepper("Urutan Eskalasi: Tier \(backupContactEscalationOrder)", value: $backupContactEscalationOrder, in: 2...5)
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
                        showingBackupContactSheet = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Simpan") {
                        let trimmedName = backupContactName.trimmingCharacters(in: .whitespacesAndNewlines)
                        let trimmedPhone = backupContactPhone.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmedName.isEmpty else {
                            backupContactFormError = "Nama kontak wajib diisi."
                            return
                        }
                        guard trimmedPhone.filter(\.isNumber).count >= 3 else {
                            backupContactFormError = "Nomor telepon wajib diisi."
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
                        showingBackupContactSheet = false
                    }
                    .bold()
                }
            }
        }
    }
    
    // MARK: - Sinkronisasi & Izin Sistem
    
    private var serverSyncCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Akun & Sinkronisasi", systemImage: "icloud.and.arrow.up.fill")
                    .font(.headline)
                    .foregroundStyle(EloraTheme.primary)
                Spacer()
                HStack(spacing: 5) {
                    Circle()
                        .fill(appState.isConnectedToBackend ? Color.green : EloraTheme.primary)
                        .frame(width: 8, height: 8)
                    Text(appState.isConnectedToBackend ? "Tersinkronisasi" : "Aktif")
                        .font(.caption.bold())
                        .foregroundStyle(appState.isConnectedToBackend ? .green : EloraTheme.primary)
                }
            }
            
            HStack(spacing: 12) {
                Button {
                    Task {
                        await appState.triggerSkeletonRefresh(showUserFeedback: true)
                    }
                } label: {
                    Label("Sinkronkan Data", systemImage: "arrow.triangle.2.circlepath")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(EloraTheme.primarySoft)
                        .foregroundStyle(EloraTheme.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                
                Button {
                    appState.performLogout()
                } label: {
                    Label("Keluar Akun", systemImage: "rectangle.portrait.and.arrow.right")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.red.opacity(0.1))
                        .foregroundStyle(.red)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .eloraCard()
    }
    
    private var systemPermissionsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Privasi & Izin Akses", systemImage: "lock.shield.fill")
                .font(.headline)
                .foregroundStyle(EloraTheme.primary)
            
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Akses Lokasi GPS")
                        .font(.subheadline.weight(.medium))
                    Text(appState.currentUser.locationAuthorized ? "Diizinkan" : "Nonaktif")
                        .font(.caption)
                        .foregroundStyle(appState.currentUser.locationAuthorized ? .green : .secondary)
                }
                Spacer()
                Button(appState.currentUser.locationAuthorized ? "Nonaktifkan" : "Aktifkan") {
                    if !appState.currentUser.locationAuthorized {
                        showingPermissionExplainer = "ELORA memerlukan izin lokasi untuk menampilkan posisi lansia dan Area Aman."
                    } else {
                        appState.currentUser.locationAuthorized = false
                        Task { await appState.refreshAllData() }
                    }
                }
                .font(.caption.bold())
                .buttonStyle(.bordered)
                .tint(EloraTheme.primary)
            }
            
            Divider()
            
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Sensor Kesehatan & Jatuh")
                        .font(.subheadline.weight(.medium))
                    Text(appState.currentUser.healthKitAuthorized ? "Diizinkan" : "Nonaktif")
                        .font(.caption)
                        .foregroundStyle(appState.currentUser.healthKitAuthorized ? .green : .secondary)
                }
                Spacer()
                Button(appState.currentUser.healthKitAuthorized ? "Nonaktifkan" : "Aktifkan") {
                    if !appState.currentUser.healthKitAuthorized {
                        showingPermissionExplainer = "ELORA memerlukan izin kesehatan untuk memantau detak jantung, SpO2, dan deteksi jatuh."
                    } else {
                        appState.currentUser.healthKitAuthorized = false
                        Task { await appState.refreshAllData() }
                    }
                }
                .font(.caption.bold())
                .buttonStyle(.bordered)
                .tint(EloraTheme.primary)
            }
            
            Divider()
            
            Toggle("Notifikasi Darurat & Pengingat", isOn: $appState.currentUser.notificationAuthorized)
                .font(.subheadline.weight(.medium))
                .tint(EloraTheme.primary)
        }
        .eloraCard()
    }
}

private struct PairedAppleWatchSettingsCard: View {
    @Bindable var appState: EloraAppState
    @Binding var watchPairingCodeInput: String
    @Binding var showingPairedWatchSheet: Bool
    @Binding var showingDisconnectWatchConfirm: Bool
    @FocusState private var isWatchCodeFocused: Bool
    
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Apple Watch Lansia", systemImage: "applewatch.watchface")
                    .font(.headline)
                    .foregroundStyle(EloraTheme.primary)
                Spacer()
                HStack(spacing: 6) {
                    Circle()
                        .fill(appState.isWatchPaired ? Color.green : Color.red)
                        .frame(width: 8, height: 8)
                    Text(appState.isWatchPaired ? "Tersambung" : "Terputus")
                        .font(.caption.bold())
                        .foregroundStyle(appState.isWatchPaired ? .green : .red)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background((appState.isWatchPaired ? Color.green : Color.red).opacity(0.12))
                .clipShape(Capsule())
            }
            
            if appState.isWatchPaired {
                VStack(alignment: .leading, spacing: 8) {
                    LabeledContent("Perangkat", value: appState.deviceStatus.deviceName)
                    LabeledContent("Sistem", value: appState.deviceStatus.watchOSVersion)
                    if let batt = appState.deviceStatus.batteryLevel {
                        LabeledContent("Baterai", value: "\(batt)%")
                    }
                }
                .font(.subheadline)
                .padding(12)
                .background(EloraTheme.primarySoft.opacity(0.6))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                
                EloraInlineFormMessageView(message: appState.watchPairingSuccessMessage, isError: false)
                
                HStack(spacing: 10) {
                    Button {
                        showingPairedWatchSheet = true
                    } label: {
                        Label("Layar Watch", systemImage: "applewatch.side.right")
                            .font(.caption.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(EloraTheme.primarySoft)
                            .foregroundStyle(EloraTheme.primary)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    
                    Button(role: .destructive) {
                        showingDisconnectWatchConfirm = true
                    } label: {
                        Label("Putuskan", systemImage: "applewatch.slash")
                            .font(.caption.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.red.opacity(0.12))
                            .foregroundStyle(.red)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            } else {
                WatchPairingLivePreviewBox()
                
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        TextField("Masukkan 6 digit kode jam", text: $watchPairingCodeInput)
                            .font(.system(.body, design: .monospaced).bold())
                            .focused($isWatchCodeFocused)
                            .keyboardType(.numberPad)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.done)
                            .onSubmit {
                                submitWatchPairingCode()
                            }
                            .padding(12)
                            .background(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(EloraTheme.cardBorder, lineWidth: 1.2)
                            )
                        
                        Button {
                            submitWatchPairingCode()
                        } label: {
                            Label("Sambungkan", systemImage: "link.badge.plus")
                                .font(.caption.bold())
                                .padding(.horizontal, 14)
                                .padding(.vertical, 13)
                                .background(EloraTheme.primary)
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                    
                    EloraInlineFormMessageView(message: appState.watchPairingErrorMessage, isError: true)
                    EloraInlineFormMessageView(message: appState.watchPairingSuccessMessage, isError: false)
                }
                
                Button {
                    showingPairedWatchSheet = true
                } label: {
                    Label("Lihat Layar Apple Watch", systemImage: "applewatch.side.right")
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
    
    private func submitWatchPairingCode() {
        isWatchCodeFocused = false
        withAnimation(.easeInOut(duration: 0.25)) {
            if appState.pairAppleWatchWithCode(watchPairingCodeInput) {
                watchPairingCodeInput = ""
            }
        }
    }
}

private struct WatchPairingLivePreviewBox: View {
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "applewatch.radiowaves.left.and.right")
                .font(.title2)
                .foregroundStyle(EloraTheme.primary)
            VStack(alignment: .leading, spacing: 4) {
                Text("Kode 6 Digit Hanya Muncul di Layar Jam")
                    .font(.caption.bold())
                    .foregroundStyle(.primary)
                Text("Lihat 6 digit kode penyambungan pada layar Apple Watch lansia (atau ketuk 'Lihat Layar Apple Watch' di bawah), lalu masukkan kodenya di sini.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(EloraTheme.primarySoft.opacity(0.75))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
#endif
