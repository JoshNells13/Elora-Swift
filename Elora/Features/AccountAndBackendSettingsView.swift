import SwiftUI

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
    
    var body: some View {
        NavigationStack {
            ZStack {
                EloraTheme.background.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 22) {
                        caregiverProfileCard
                        
                        if let elderly = appState.currentElderly {
                            elderlyConsentCard(elderly)
                        }
                        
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
            .eloraKeyboardDismissToolbar()
            .navigationTitle("Profil & Privasi")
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
                Text("Apple Watch lansia akan terputus dari HP dan menampilkan kode acak baru di layar jam hingga disambungkan kembali.")
            }
            .alert("Penjelasan Izin Akses", isPresented: Binding(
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
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Image(systemName: "person.crop.circle.fill")
                    .font(.system(size: 46))
                    .foregroundStyle(EloraTheme.primary)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(appState.currentUser.fullName)
                        .font(.title3.bold())
                    Text(appState.currentUser.email)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("\(appState.currentUser.role.rawValue) • Urutan Eskalasi #\(appState.currentUser.escalationOrder)")
                        .font(.caption.bold())
                        .foregroundStyle(EloraTheme.primary)
                }
                Spacer()
            }
            
            Divider()
            
            Toggle("Terhubung dengan Profil Lansia", isOn: $appState.currentUser.hasActiveRelation)
                .font(.subheadline.weight(.medium))
                .tint(EloraTheme.primary)
                .onChange(of: appState.currentUser.hasActiveRelation) { _, _ in
                    Task { await appState.refreshAllData() }
                }
            
            if !appState.currentUser.hasActiveRelation {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Masukkan Kode Undangan Keluarga")
                        .font(.caption.bold())
                    TextField("Contoh: ELR-2026-KLRG", text: $invitationCodeInput)
                        .focused($focusedMainField, equals: .invitationCode)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .submitLabel(.go)
                        .onSubmit {
                            submitInvitationCode()
                        }
                        .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
                        .padding(12)
                        .background(EloraTheme.primarySoft.opacity(0.6))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .contentShape(Rectangle())
                        .onTapGesture {
                            focusedMainField = .invitationCode
                        }
                    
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
                            Text("Hubungkan Sekarang")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(EloraTheme.primary)
                    .disabled(isSubmittingInvitation)
                }
                .padding(.top, 4)
            }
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
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Profil & Data Lansia", systemImage: "person.text.rectangle.fill")
                    .font(.headline)
                    .foregroundStyle(EloraTheme.primary)
                Spacer()
                Button {
                    openEditElderlySheet(elderly)
                } label: {
                    Label("Edit Data Lansia", systemImage: "pencil.circle.fill")
                        .font(.caption.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(EloraTheme.primary)
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            
            let genderText: String = {
                if elderly.gender.isEmpty { return "Belum diisi" }
                return elderly.gender == "female" ? "Perempuan" : "Laki-laki"
            }()
            let ageSuffix = elderly.age > 0 ? " (\(elderly.age) thn)" : ""
            
            LabeledContent("Nama Lengkap", value: "\(elderly.fullName)\(ageSuffix)")
                .font(.subheadline)
            LabeledContent("Panggilan", value: elderly.nickname.isEmpty ? "Belum diisi" : elderly.nickname)
                .font(.subheadline)
            LabeledContent("Tanggal Lahir", value: appState.keepElderlyProfileFieldsEmptyUntilEdited ? "Belum diisi" : elderly.dateOfBirth.formatted(date: .abbreviated, time: .omitted))
                .font(.subheadline)
            LabeledContent("Jenis Kelamin", value: genderText)
                .font(.subheadline)
            LabeledContent("Telepon Lansia", value: elderly.phone.isEmpty ? "Belum diisi" : elderly.phone)
                .font(.subheadline)
            LabeledContent("Hubungan Keluarga", value: elderly.relationship.isEmpty ? "Belum diisi" : elderly.relationship)
                .font(.subheadline)
            LabeledContent("Golongan Darah", value: (appState.medicalID.bloodType.isEmpty || appState.medicalID.bloodType == "-") ? "Belum diisi" : appState.medicalID.bloodType)
                .font(.subheadline)
            LabeledContent("RS Rujukan Biasa", value: (appState.medicalID.preferredHospital.isEmpty || appState.medicalID.preferredHospital == "-") ? "Belum diisi" : appState.medicalID.preferredHospital)
                .font(.subheadline)
            LabeledContent("Telepon RS / IGD", value: appState.medicalID.preferredHospitalPhone.isEmpty ? "Belum diisi" : appState.medicalID.preferredHospitalPhone)
                .font(.subheadline)
            LabeledContent("Dokter Utama", value: appState.medicalID.primaryDoctorName.isEmpty ? "Belum diisi" : appState.medicalID.primaryDoctorName)
                .font(.subheadline)
            LabeledContent("BPJS / Asuransi", value: appState.medicalID.insuranceOrBPJSNumber.isEmpty ? "Belum diisi" : appState.medicalID.insuranceOrBPJSNumber)
                .font(.subheadline)
            LabeledContent("Zona Waktu", value: elderly.timezone.isEmpty ? "Belum diisi" : elderly.timezone)
                .font(.subheadline)
            LabeledContent("Status Persetujuan", value: appState.currentUser.consentStatus.displayLabel)
                .font(.subheadline)
            
            Button {
                withAnimation(.easeInOut(duration: 0.25)) {
                    appState.resetElderlyProfileToEmptyExceptName()
                    appState.showFeedback(
                        type: .info,
                        title: "Data Profil Dikosongkan",
                        message: "Kolom profil selain Nama Lengkap telah dikosongkan dan siap diisi ulang."
                    )
                }
            } label: {
                Label("Kosongkan Field Profil Selain Nama Lansia", systemImage: "eraser.line.dashed.fill")
                    .font(.caption.bold())
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 10)
                    .background(EloraTheme.primarySoft)
                    .foregroundStyle(EloraTheme.primary)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
            
            Divider()
            
            Text("Cakupan Data yang Diizinkan:")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            
            ForEach(elderly.consentSummary, id: \.self) { item in
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(EloraTheme.primary)
                        .font(.caption)
                    Text(item)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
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
                
                Section("Relasi Keluarga & RS Rujukan Biasa") {
                    TextField("Hubungan Keluarga (mis. Ayah / Ibu / Kakek / Nenek)", text: $editRelationship)
                    Picker("Golongan Darah", selection: $editBloodType) {
                        Text("Belum Diisi").tag("")
                        ForEach(["O+", "O-", "A+", "A-", "B+", "B-", "AB+", "AB-"], id: \.self) { bt in
                            Text(bt).tag(bt)
                        }
                    }
                    TextField("Nama Rumah Sakit Biasa / Rujukan", text: $editPreferredHospital)
                    TextField("Nomor Telepon RS / IGD", text: $editPreferredHospitalPhone)
                        .keyboardType(.phonePad)
                    TextField("Alamat / Unit Layanan RS", text: $editPreferredHospitalAddress)
                    Picker("Zona Waktu", selection: $editTimezone) {
                        Text("Belum Diisi").tag("")
                        Text("WIB (Asia/Jakarta)").tag("Asia/Jakarta")
                        Text("WITA (Asia/Makassar)").tag("Asia/Makassar")
                        Text("WIT (Asia/Jayapura)").tag("Asia/Jayapura")
                    }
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
                            editElderlyFormError = "Nama lengkap lansia wajib diisi agar profil dapat disimpan."
                            appState.showFeedback(
                                type: .error,
                                title: "Data Belum Lengkap",
                                message: "Nama lengkap lansia wajib diisi sebelum menyimpan."
                            )
                            return
                        }
                        let trimmedPhone = editPhone.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmedPhone.isEmpty && trimmedPhone.filter(\.isNumber).count < 8 {
                            editElderlyFormError = "Nomor telepon lansia sebaiknya minimal 8 digit angka yang valid."
                            return
                        }
                        let trimmedHospPhone = editPreferredHospitalPhone.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmedHospPhone.isEmpty && trimmedHospPhone.filter(\.isNumber).count < 3 {
                            editElderlyFormError = "Nomor telepon rumah sakit atau IGD tidak valid."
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
        editGender = elderly.gender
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
            HStack {
                Label("Alergi & Riwayat Medis Lansia", systemImage: "allergens.fill")
                    .font(.headline)
                    .foregroundStyle(EloraTheme.primary)
                Spacer()
            }
            
            // Bagian Alergi
            HStack {
                Text("Daftar Alergi (\(appState.medicalID.allergyItems.count))")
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
                    Label("Tambah Alergi", systemImage: "plus.circle.fill")
                        .font(.caption2.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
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
                                Text("Reaksi: \(item.reaction)")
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
                                .foregroundStyle(EloraTheme.primary)
                        }
                        .buttonStyle(.plain)
                        
                        Button(role: .destructive) {
                            appState.deleteMedicalAllergy(id: item.id)
                        } label: {
                            Image(systemName: "trash.circle.fill")
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(10)
                    .background(Color.red.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
            
            Divider()
            
            // Bagian Kondisi Medis
            HStack {
                Text("Riwayat Kondisi Medis (\(appState.medicalID.conditionItems.count))")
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
                    Label("Tambah Kondisi", systemImage: "plus.circle.fill")
                        .font(.caption2.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(EloraTheme.primary)
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            
            if appState.medicalID.conditionItems.isEmpty {
                Text("Belum ada riwayat penyakit tercatat.")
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
                                .foregroundStyle(EloraTheme.primary)
                        }
                        .buttonStyle(.plain)
                        
                        Button(role: .destructive) {
                            appState.deleteMedicalCondition(id: item.id)
                        } label: {
                            Image(systemName: "trash.circle.fill")
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(10)
                    .background(EloraTheme.primarySoft.opacity(0.6))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
        }
        .eloraCard()
    }
    
    // MARK: - CRUD Kontak Cadangan (Tetangga, Rumah Sakit, Kerabat)
    
    private var backupEmergencyContactsCRUDCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Label("Kontak Cadangan (Tetangga & RS)", systemImage: "person.2.wave.2.fill")
                        .font(.headline)
                        .foregroundStyle(EloraTheme.primary)
                    Text("Kontak darurat lokal seperti tetangga atau rumah sakit yang otomatis dihubungi pada eskalasi darurat")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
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
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(EloraTheme.primary)
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            
            if appState.medicalID.backupContacts.isEmpty {
                Text("Belum ada kontak cadangan tercatat. Tambahkan kontak tetangga atau rumah sakit rujukan.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(appState.medicalID.backupContacts) { contact in
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: contact.category.icon)
                            .foregroundStyle(contact.category == .hospital ? .red : EloraTheme.primary)
                            .padding(.top, 2)
                        VStack(alignment: .leading, spacing: 2) {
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
                            Text("\(contact.phone) • Urutan Eskalasi #\(contact.escalationOrder)")
                                .font(.caption2.weight(.medium))
                            if !contact.relationshipOrNote.isEmpty {
                                Text(contact.relationshipOrNote)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            if !contact.addressOrDetail.isEmpty {
                                Text(contact.addressOrDetail)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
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
                                .foregroundStyle(EloraTheme.primary)
                        }
                        .buttonStyle(.plain)
                        
                        Button(role: .destructive) {
                            appState.deleteBackupEmergencyContact(id: contact.id)
                        } label: {
                            Image(systemName: "trash.circle.fill")
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(10)
                    .background(EloraTheme.primarySoft.opacity(0.5))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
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
                            appState.showFeedback(
                                type: .error,
                                title: "Data Belum Lengkap",
                                message: "Mohon isi nama pemicu alergi sebelum menyimpan."
                            )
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
                            conditionFormError = "Nama kondisi medis atau riwayat penyakit wajib diisi."
                            appState.showFeedback(
                                type: .error,
                                title: "Data Belum Lengkap",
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
                        showingBackupContactSheet = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Simpan") {
                        let trimmedName = backupContactName.trimmingCharacters(in: .whitespacesAndNewlines)
                        let trimmedPhone = backupContactPhone.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmedName.isEmpty else {
                            backupContactFormError = "Nama kontak cadangan atau rumah sakit wajib diisi."
                            appState.showFeedback(
                                type: .error,
                                title: "Data Belum Lengkap",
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
                        showingBackupContactSheet = false
                    }
                    .bold()
                }
            }
        }
    }
    
    // MARK: - Sinkronisasi & Izin Sistem (Koneksi Apple Watch diekstrak agar timer 1 detik tidak mengganggu fokus mengetik)
    
    private var serverSyncCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Status Sinkronisasi Akun ELORA", systemImage: "icloud.and.arrow.up.fill")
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
            
            Text("Seluruh data kesehatan, lokasi, perjalanan, jadwal obat, dan profil medis lansia disinkronkan secara otomatis dan aman dengan layanan ELORA.")
                .font(.caption)
                .foregroundStyle(.secondary)
            
            Button {
                Task {
                    await appState.triggerSkeletonRefresh(showUserFeedback: true)
                }
            } label: {
                Label("Perbarui & Sinkronkan Data Sekarang", systemImage: "arrow.triangle.2.circlepath")
                    .font(.caption.bold())
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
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
                    .padding(.vertical, 10)
                    .background(Color.red.opacity(0.1))
                    .foregroundStyle(.red)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .eloraCard()
    }
    
    private var systemPermissionsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Pengaturan Privasi & Izin Akses", systemImage: "lock.shield.fill")
                .font(.headline)
                .foregroundStyle(EloraTheme.primary)
            
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Akses Lokasi Lansia")
                        .font(.subheadline.weight(.medium))
                    Text(appState.currentUser.locationAuthorized ? "Diizinkan" : "Nonaktif")
                        .font(.caption)
                        .foregroundStyle(appState.currentUser.locationAuthorized ? .green : .secondary)
                }
                Spacer()
                Button(appState.currentUser.locationAuthorized ? "Nonaktifkan" : "Aktifkan") {
                    if !appState.currentUser.locationAuthorized {
                        showingPermissionExplainer = "ELORA membutuhkan akses lokasi untuk menampilkan posisi terakhir lansia dan memberi tahu keluarga saat keluar dari Area Aman."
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
                VStack(alignment: .leading, spacing: 4) {
                    Text("Akses Data Kesehatan & Deteksi Jatuh")
                        .font(.subheadline.weight(.medium))
                    Text(appState.currentUser.healthKitAuthorized ? "Diizinkan" : "Nonaktif")
                        .font(.caption)
                        .foregroundStyle(appState.currentUser.healthKitAuthorized ? .green : .secondary)
                }
                Spacer()
                Button(appState.currentUser.healthKitAuthorized ? "Nonaktifkan" : "Aktifkan") {
                    if !appState.currentUser.healthKitAuthorized {
                        showingPermissionExplainer = "ELORA membutuhkan izin akses kesehatan untuk menampilkan detak jantung, saturasi oksigen, dan deteksi jatuh lansia dari Apple Watch."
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
            
            Toggle("Notifikasi Darurat, Deteksi Kesehatan & Jatuh", isOn: $appState.currentUser.notificationAuthorized)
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
                Label("Koneksi Apple Watch Lansia", systemImage: "applewatch.watchface")
                    .font(.headline)
                    .foregroundStyle(EloraTheme.primary)
                Spacer()
                HStack(spacing: 6) {
                    Circle()
                        .fill(appState.isWatchPaired ? Color.green : Color.red)
                        .frame(width: 8, height: 8)
                    Text(appState.isWatchPaired ? "Tersambung" : "Belum Tersambung")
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
                        .font(.subheadline)
                    LabeledContent("Sistem Watch", value: appState.deviceStatus.watchOSVersion)
                        .font(.subheadline)
                    if let batt = appState.deviceStatus.batteryLevel {
                        LabeledContent("Baterai Jam", value: "\(batt)%")
                            .font(.subheadline)
                    }
                    if let lastSync = appState.deviceStatus.lastSyncTime {
                        LabeledContent("Sinkronisasi", value: lastSync.formatted(date: .omitted, time: .shortened))
                            .font(.subheadline)
                    }
                }
                .padding(12)
                .background(EloraTheme.primarySoft.opacity(0.6))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                
                EloraInlineFormMessageView(message: appState.watchPairingSuccessMessage, isError: false)
                
                Button {
                    showingPairedWatchSheet = true
                } label: {
                    Label("Lihat Tampilan Apple Watch Lansia (SOS, Kesehatan & Jatuh)", systemImage: "applewatch.side.right")
                        .font(.caption.bold())
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 10)
                        .background(EloraTheme.primarySoft)
                        .foregroundStyle(EloraTheme.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                
                Button(role: .destructive) {
                    showingDisconnectWatchConfirm = true
                } label: {
                    Label("Putuskan Koneksi Apple Watch", systemImage: "applewatch.slash")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(Color.red.opacity(0.12))
                        .foregroundStyle(.red)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            } else {
                Text("Apple Watch lansia saat ini belum tersambung dan sedang memunculkan 6 digit kode acak yang berubah otomatis setiap 30 detik. Masukkan kode tersebut di bawah ini untuk menyambungkan:")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                
                WatchPairingLivePreviewBox(appState: appState) { code in
                    watchPairingCodeInput = code
                }
                
                VStack(alignment: .leading, spacing: 8) {
                    Text("Masukkan 6 Digit Kode dari Apple Watch di HP:")
                        .font(.caption.bold())
                    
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
                            .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
                            .padding(11)
                            .background(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .stroke(EloraTheme.cardBorder, lineWidth: 1.2)
                            )
                            .contentShape(Rectangle())
                            .onTapGesture {
                                isWatchCodeFocused = true
                            }
                        
                        Button {
                            submitWatchPairingCode()
                        } label: {
                            Label("Sambungkan", systemImage: "link.badge.plus")
                                .font(.caption.bold())
                                .padding(.horizontal, 14)
                                .padding(.vertical, 12)
                                .background(EloraTheme.primary)
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                    
                    EloraInlineFormMessageView(message: appState.watchPairingErrorMessage, isError: true)
                    EloraInlineFormMessageView(message: appState.watchPairingSuccessMessage, isError: false)
                }
                
                Button {
                    showingPairedWatchSheet = true
                } label: {
                    Label("Lihat Layar Apple Watch Lansia", systemImage: "applewatch.side.right")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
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
    @Bindable var appState: EloraAppState
    let onFillCode: (String) -> Void
    
    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Label("Layar Apple Watch Saat Ini", systemImage: "applewatch.radiowaves.left.and.right")
                    .font(.caption.bold())
                    .foregroundStyle(EloraTheme.primary)
                Spacer()
                Button {
                    appState.regenerateWatchPairingCode()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.clockwise")
                        Text("Ubahkan Kode (\(appState.watchPairingCodeCountdown)d)")
                    }
                    .font(.caption2.bold())
                    .foregroundStyle(EloraTheme.primary)
                }
                .buttonStyle(.plain)
            }
            
            HStack(spacing: 8) {
                ForEach(Array(appState.currentWatchPairingCode.enumerated()), id: \.offset) { _, digit in
                    Text(String(digit))
                        .font(.system(size: 20, weight: .black, design: .monospaced))
                        .foregroundStyle(EloraTheme.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(EloraTheme.cardBorder, lineWidth: 1.2)
                        )
                }
            }
            
            HStack {
                Text("Kode di jam berubah otomatis dalam \(appState.watchPairingCodeCountdown) detik")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Isi Kode Ini") {
                    onFillCode(appState.currentWatchPairingCode)
                }
                .font(.caption2.bold())
                .foregroundStyle(EloraTheme.primary)
            }
        }
        .padding(12)
        .background(EloraTheme.primarySoft.opacity(0.75))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

