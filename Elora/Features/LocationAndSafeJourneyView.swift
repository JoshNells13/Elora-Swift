import SwiftUI
import MapKit

struct LocationAndSafeJourneyView: View {
    @Bindable var appState: EloraAppState
    @State private var cameraPosition: MapCameraPosition = .automatic
    @State private var showingAddSafeZone = false
    @State private var newZoneName = ""
    @State private var newZoneRadius: Double = 250
    @State private var safeZoneFormError: String? = nil
    @State private var showingStartJourney = false
    @State private var newJourneyTitle = ""
    @State private var newJourneyDestination = ""
    @State private var journeyFormError: String? = nil
    
    var body: some View {
        NavigationStack {
            ZStack {
                EloraTheme.background.ignoresSafeArea()
                
                ScrollView {
                    if appState.isSkeletonLoading {
                        EloraSkeletonDashboardView()
                            .padding(.horizontal, 20)
                            .padding(.vertical, 16)
                    } else {
                        VStack(spacing: 22) {
                            mapCardSection
                            
                            walkingSimulationCard
                            
                            currentLocationCard
                            
                            journeyModeCard
                            
                            safeZonesCard
                            
                            locationHistoryCard
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 16)
                    }
                }
                .refreshable {
                    await appState.triggerSkeletonRefresh()
                }
            }
            .navigationTitle("Lokasi & Area Aman")
            .navigationBarTitleDisplayMode(.inline)
            .eloraPageHeaderLogo(subtitle: "Lokasi")
            .sheet(isPresented: $showingAddSafeZone) {
                addSafeZoneSheet
            }
            .sheet(isPresented: $showingStartJourney) {
                startJourneySheet
            }
        }
    }
    
    private var mapCardSection: some View {
        ZStack(alignment: .bottomLeading) {
            Map(position: $cameraPosition) {
                if let loc = appState.latestLocation {
                    Annotation(
                        loc.isDeviceOnline ? (appState.currentElderly?.fullName ?? "Lansia") : "Lokasi Terakhir",
                        coordinate: loc.coordinate
                    ) {
                        Image(systemName: loc.isDeviceOnline ? "figure.walk.circle.fill" : "clock.circle.fill")
                            .font(.system(size: 34))
                            .foregroundStyle(EloraTheme.primary)
                            .background(Circle().fill(.white))
                            .shadow(radius: 4)
                    }
                }
                
                ForEach(appState.safeZones.filter(\.isActive)) { zone in
                    MapCircle(
                        center: CLLocationCoordinate2D(latitude: zone.latitude, longitude: zone.longitude),
                        radius: zone.radiusMeters
                    )
                    .foregroundStyle(EloraTheme.primary.opacity(0.18))
                    .stroke(EloraTheme.primary, lineWidth: 2)
                }
            }
            .frame(height: 240)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(EloraTheme.cardBorder, lineWidth: 1)
            )
            
            if let loc = appState.latestLocation {
                Text(loc.isDeviceOnline ? "Diperbarui \(loc.timestamp, style: .relative) lalu" : "Lokasi Terakhir Diketahui")
                    .font(.caption.bold())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.92))
                    .foregroundStyle(EloraTheme.primary)
                    .clipShape(Capsule())
                    .padding(14)
            }
        }
    }
    
    private var walkingSimulationCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Ayo Jalan", systemImage: "figure.walk.motion")
                    .font(.headline)
                    .foregroundStyle(EloraTheme.primary)
                Spacer()
                Text(appState.isWalkingSimulationActive ? "Sedang Berjalan" : "Diam")
                    .font(.caption2.bold())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(appState.isWalkingSimulationActive ? Color.green.opacity(0.16) : EloraTheme.primarySoft)
                    .foregroundStyle(appState.isWalkingSimulationActive ? .green : EloraTheme.primary)
                    .clipShape(Capsule())
            }
            
            Text("Pergerakan GPS lansia berjalan kaki langkah demi langkah dari rumah, melewati taman, hingga keluar batas Area Aman.")
                .font(.caption)
                .foregroundStyle(.secondary)
            
            HStack(spacing: 10) {
                Button {
                    if appState.isWalkingSimulationActive {
                        appState.stopSimulatedWalkingMovement()
                    } else {
                        appState.startSimulatedWalkingMovement()
                    }
                } label: {
                    Label(
                        appState.isWalkingSimulationActive ? "Hentikan Jalan" : "Mulai Jalan Otomatis",
                        systemImage: appState.isWalkingSimulationActive ? "stop.circle.fill" : "play.circle.fill"
                    )
                    .font(.caption.bold())
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(appState.isWalkingSimulationActive ? Color.red.opacity(0.14) : EloraTheme.primary)
                    .foregroundStyle(appState.isWalkingSimulationActive ? .red : .white)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                
                Button {
                    appState.stepSimulatedWalkingLocation()
                } label: {
                    Label("Maju 1 Titik", systemImage: "forward.step.fill")
                        .font(.caption.bold())
                        .padding(.horizontal, 14)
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
    
    private var currentLocationCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Titik Lokasi", systemImage: "mappin.and.ellipse")
                    .font(.headline)
                    .foregroundStyle(EloraTheme.primary)
                Spacer()
                if appState.isWatchPaired, let loc = appState.latestLocation {
                    FreshnessBadge(freshness: loc.freshness)
                }
            }
            
            if appState.isWatchPaired, let loc = appState.latestLocation {
                Text(loc.addressName)
                    .font(.body.weight(.semibold))
                
                HStack {
                    Text(loc.statusLabel)
                    Spacer()
                    Text("Akurasi ±\(Int(loc.accuracyMeters))m")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            } else {
                Text(
                    appState.isWatchPaired
                    ? "Lokasi belum tersedia."
                    : "Apple Watch belum terhubung. Sambungkan kode Apple Watch untuk menampilkan titik lokasi terkini lansia."
                )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            
            if appState.isWatchPaired {
                Button {
                    appState.requestCurrentDeviceLocation(centerSafeZoneHere: true)
                    if let loc = appState.latestLocation {
                        cameraPosition = .region(
                            MKCoordinateRegion(
                                center: loc.coordinate,
                                span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
                            )
                        )
                    }
                } label: {
                    Label("Atur ke Lokasi Saat Ini (GPS Perangkat)", systemImage: "location.viewfinder")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(EloraTheme.primarySoft)
                        .foregroundStyle(EloraTheme.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
            }
        }
        .eloraCard()
        .onAppear {
            if appState.isWatchPaired {
                appState.requestCurrentDeviceLocation()
            }
        }
        .onChange(of: appState.latestLocation) { _, newLoc in
            if let newLoc {
                cameraPosition = .region(
                    MKCoordinateRegion(
                        center: newLoc.coordinate,
                        span: MKCoordinateSpan(latitudeDelta: 0.012, longitudeDelta: 0.012)
                    )
                )
            }
        }
    }
    
    private var journeyModeCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Perjalanan Lansia", systemImage: "figure.walk.motion")
                    .font(.headline)
                    .foregroundStyle(EloraTheme.primary)
                Spacer()
                if appState.activeJourney == nil {
                    Button {
                        journeyFormError = nil
                        showingStartJourney = true
                    } label: {
                        Text("+ Mulai")
                            .font(.caption.bold())
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(EloraTheme.primarySoft)
                            .foregroundStyle(EloraTheme.primary)
                            .clipShape(Capsule())
                    }
                }
            }
            
            if let journey = appState.activeJourney, journey.isActive {
                VStack(alignment: .leading, spacing: 8) {
                    Text(journey.title)
                        .font(.subheadline.bold())
                    if let dest = journey.destinationName, !dest.isEmpty {
                        Text("Tujuan: \(dest)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    Button {
                        appState.endActiveJourney()
                    } label: {
                        Label("Tiba dengan Aman (Selesai)", systemImage: "checkmark.circle.fill")
                            .font(.subheadline.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(EloraTheme.primary)
                    .padding(.top, 4)
                }
            } else {
                Text("Tidak ada perjalanan aktif saat ini.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .eloraCard()
    }
    
    private var safeZonesCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Area Aman", systemImage: "shield.lefthalf.filled")
                    .font(.headline)
                    .foregroundStyle(EloraTheme.primary)
                Spacer()
                Button {
                    safeZoneFormError = nil
                    showingAddSafeZone = true
                } label: {
                    Text("+ Tambah")
                        .font(.caption.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(EloraTheme.primarySoft)
                        .foregroundStyle(EloraTheme.primary)
                        .clipShape(Capsule())
                }
            }
            
            ForEach(appState.safeZones) { zone in
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(zone.name)
                            .font(.subheadline.weight(.semibold))
                        Text("Radius \(Int(zone.radiusMeters)) meter")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { zone.isActive },
                        set: { _ in appState.toggleSafeZone(id: zone.id) }
                    ))
                    .labelsHidden()
                    .tint(EloraTheme.primary)
                }
                .padding(.vertical, 4)
            }
        }
        .eloraCard()
    }
    
    private var locationHistoryCard: some View {
        let sampledHistory = Array(appState.locationHistory.prefix(5))
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Riwayat Kunjungan", systemImage: "clock.arrow.circlepath")
                    .font(.headline)
                    .foregroundStyle(EloraTheme.primary)
                Spacer()
                if appState.isWatchPaired && !sampledHistory.isEmpty {
                    Text("\(sampledHistory.count) Titik Terpilih")
                        .font(.caption2.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(EloraTheme.primarySoft)
                        .foregroundStyle(EloraTheme.primary)
                        .clipShape(Capsule())
                }
            }
            
            if !appState.isWatchPaired || sampledHistory.isEmpty {
                Text(
                    appState.isWatchPaired
                    ? "Belum ada riwayat kunjungan tercatat."
                    : "Riwayat kunjungan kosong karena Apple Watch belum terhubung."
                )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(sampledHistory) { item in
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.addressName)
                                .font(.subheadline.weight(.medium))
                            Text(item.timestamp.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("±\(Int(item.accuracyMeters))m")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .eloraCard()
    }
    
    private var addSafeZoneSheet: some View {
        NavigationStack {
            Form {
                if let error = safeZoneFormError {
                    Section {
                        EloraInlineFormMessageView(message: error, isError: true)
                    }
                }
                
                Section("Detail Area Aman") {
                    TextField("Nama Lokasi (mis. Rumah / Klinik)", text: $newZoneName)
                    VStack(alignment: .leading) {
                        Text("Radius Area Aman: \(Int(newZoneRadius)) meter")
                        Slider(value: $newZoneRadius, in: 100...1000, step: 50)
                            .tint(EloraTheme.primary)
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .eloraKeyboardDismissToolbar()
            .navigationTitle("Tambah Area Aman")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") {
                        safeZoneFormError = nil
                        showingAddSafeZone = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Simpan") {
                        let trimmed = newZoneName.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else {
                            safeZoneFormError = "Nama lokasi Area Aman wajib diisi (contoh: Rumah atau Klinik)."
                            appState.showFeedback(
                                type: .error,
                                title: "Data Belum Lengkap",
                                message: "Nama lokasi Area Aman wajib diisi terlebih dahulu."
                            )
                            return
                        }
                        safeZoneFormError = nil
                        appState.addSafeZone(name: trimmed, radiusMeters: newZoneRadius)
                        newZoneName = ""
                        showingAddSafeZone = false
                    }
                    .bold()
                }
            }
        }
    }
    
    private var startJourneySheet: some View {
        NavigationStack {
            Form {
                if let error = journeyFormError {
                    Section {
                        EloraInlineFormMessageView(message: error, isError: true)
                    }
                }
                
                Section("Informasi Perjalanan") {
                    TextField("Kegiatan Perjalanan (mis. Jalan Pagi)", text: $newJourneyTitle)
                    TextField("Tujuan (Opsional)", text: $newJourneyDestination)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .eloraKeyboardDismissToolbar()
            .navigationTitle("Mulai Perjalanan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") {
                        journeyFormError = nil
                        showingStartJourney = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Mulai") {
                        let trimmedTitle = newJourneyTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmedTitle.isEmpty else {
                            journeyFormError = "Nama kegiatan perjalanan wajib diisi (contoh: Jalan Pagi atau Kontrol ke RS)."
                            appState.showFeedback(
                                type: .error,
                                title: "Data Belum Lengkap",
                                message: "Mohon isi nama kegiatan perjalanan sebelum memulai pemantauan."
                            )
                            return
                        }
                        journeyFormError = nil
                        let trimmedDest = newJourneyDestination.trimmingCharacters(in: .whitespacesAndNewlines)
                        appState.startJourney(
                            title: trimmedTitle,
                            destination: trimmedDest.isEmpty ? nil : trimmedDest,
                            startedBy: appState.currentUser.fullName
                        )
                        newJourneyTitle = ""
                        newJourneyDestination = ""
                        showingStartJourney = false
                    }
                    .bold()
                }
            }
        }
    }
}
