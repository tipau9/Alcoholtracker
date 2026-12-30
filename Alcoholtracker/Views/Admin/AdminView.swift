import SwiftUI

// MARK: - AdminView

struct AdminView: View {
    @Environment(SupabaseService.self) private var supabase

    @State private var metrics: [AdminMetric] = []
    @State private var queue: [AdminQueueItem] = []
    @State private var catalog: [AdminQueueItem] = []
    @State private var reports: [AdminReport] = []
    @State private var flags: [AdminFeatureFlag] = []
    @State private var audit: [AdminAuditEntry] = []
    @State private var adminUsers: [AdminUserRole] = []
    @State private var blockedVoters: [AdminBlockedVoter] = []
    @State private var selectedSection: AdminSection = .moderation
    @State private var isLoading = false
    @State private var errorText: String?
    @State private var showFlagEditor = false
    @State private var editingFlag: AdminFeatureFlag?
    @State private var editingDrink: AdminQueueItem?
    @State private var editingMix: AdminQueueItem?
    @State private var catalogSearch = ""
    @State private var catalogStatus = "approved"
    @State private var catalogOffset = 0
    @State private var canLoadMoreCatalog = false
    @State private var selectedReportItem: AdminQueueItem?
    @State private var selectedModerationIDs: Set<UUID> = []
    @State private var showRoleEditor = false
    @State private var showBlockEditor = false
    @State private var showMetrics = true

    var body: some View {
        NavigationStack {
            ZStack {
                Color.appBackground.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        header
                    if showMetrics { metricGrid }
                    sectionPicker
                        sectionContent
                    }
                    .padding(20)
                    .padding(.bottom, 32)
                }
            }
            .navigationTitle("Admin")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { Task { await reloadAll() } } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(isLoading)
                }
            }
            .task { await reloadAll() }
            .refreshable { await reloadAll() }
            .sheet(isPresented: $showFlagEditor) {
                AdminFlagEditor(flag: editingFlag) { key, enabled, isPublic, value, description in
                try await supabase.setAdminFeatureFlag(
                    key: key,
                    enabled: enabled,
                    isPublic: isPublic,
                    value: value,
                    description: description
                )
                await reloadFlagsOnly()
            }
        }
            .sheet(item: $editingDrink) { item in
                AdminDrinkEditor(item: item) { name, category, volume, abv, calories, iconName in
                try await supabase.updateAdminDrink(
                    id: item.id,
                    name: name,
                    category: category,
                    volume: volume,
                    abv: abv,
                    calories: calories,
                    iconName: iconName
                )
                await reloadCatalogOnly(reset: true)
            }
        }
            .sheet(item: $editingMix) { item in
                AdminMixEditor(item: item) { name, ingredients, totalVolume, totalABV, calories in
                try await supabase.updateAdminMix(
                    id: item.id,
                    name: name,
                    ingredients: ingredients,
                    totalVolume: totalVolume,
                    totalABV: totalABV,
                    calories: calories
                )
                await reloadCatalogOnly(reset: true)
            }
        }
        .sheet(isPresented: $showRoleEditor) {
            AdminRoleEditor { userID, role in
                try await supabase.setAdminUserRole(userID: userID, role: role)
                await reloadSecurityOnly()
            }
        }
            .sheet(isPresented: $showBlockEditor) {
            AdminBlockEditor { voter, reason in
                try await supabase.setAdminVoterBlock(voter: voter, blocked: true, reason: reason)
                await reloadSecurityOnly()
            }
        }
            .alert("Admin-Fehler", isPresented: Binding(
                get: { errorText != nil },
                set: { if !$0 { errorText = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorText ?? "")
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Image(systemName: "lock.shield.fill")
                    .foregroundStyle(Color.appAccent)
                Text("Servergeschützter Adminbereich")
                    .font(.appTitle)
                    .foregroundStyle(Color.appText)
            }
            Text("Alle Aktionen werden über Admin-RPCs geprüft und im Audit Log gespeichert.")
                .font(.appCaption)
                .foregroundStyle(Color.appTextDim)
            Button {
                withAnimation(.appSpring) { showMetrics.toggle() }
            } label: {
                Label(showMetrics ? "Metriken ausblenden" : "Metriken anzeigen", systemImage: showMetrics ? "chevron.up" : "chevron.down")
                    .font(.appCaptionBold)
            }
            .foregroundStyle(Color.appAccent)
        }
    }

    private var metricGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
            ForEach(metrics) { metric in
                VStack(alignment: .leading, spacing: 6) {
                    Text(metricLabel(metric.metric))
                        .font(.appMicro)
                        .foregroundStyle(Color.appTextDim)
                    Text("\(metric.value)")
                        .font(.appTitle)
                        .foregroundStyle(Color.appAccent)
                        .monospacedDigit()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(Color.appCard)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(Color.appBorder, lineWidth: 0.5)
                )
            }
        }
    }

    private var sectionPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(AdminSection.allCases, id: \.self) { section in
                    Button {
                        selectedSection = section
                    } label: {
                        Label(section.title, systemImage: section.icon)
                            .font(.appCaptionBold)
                            .foregroundStyle(selectedSection == section ? Color.appBackground : Color.appText)
                            .padding(.horizontal, 12)
                            .frame(height: 44)
                            .background(selectedSection == section ? Color.appAccent : Color.appCard)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private var sectionContent: some View {
        switch selectedSection {
        case .moderation:
            adminSection(title: "Moderation", empty: "Keine offenen Produkte oder Mixes.") {
                if !queue.isEmpty {
                    AdminBulkActionBar(
                        selectedCount: selectedModerationIDs.count,
                        allSelected: !queue.isEmpty && selectedModerationIDs.count == queue.count,
                        toggleAll: {
                            if selectedModerationIDs.count == queue.count {
                                selectedModerationIDs.removeAll()
                            } else {
                                selectedModerationIDs = Set(queue.map(\.id))
                            }
                        },
                        approve: { Task { await bulkSetModerationStatus("approved") } },
                        reject: { Task { await bulkSetModerationStatus("rejected") } },
                        block: { Task { await bulkBlockContributors() } }
                    )
                }
                ForEach(queue) { item in
                            AdminQueueRow(
                                item: item,
                                isSelected: selectedModerationIDs.contains(item.id),
                                toggleSelection: {
                                    if selectedModerationIDs.contains(item.id) {
                                        selectedModerationIDs.remove(item.id)
                                    } else {
                                        selectedModerationIDs.insert(item.id)
                                    }
                                },
                                onEdit: { edit(item) },
                                onBlockVoter: { voter in
                                    await runAdminAction {
                                        try await supabase.setAdminVoterBlock(voter: voter, blocked: true, reason: "Blocked from moderation queue")
                                        await reloadModerationOnly()
                                    }
                                }
                            ) { status in
                                await runAdminAction {
                                    try await supabase.setAdminModerationStatus(
                                        itemType: item.itemType,
                                        id: item.id,
                                        status: status,
                                        reason: status == "approved" ? "Approved in app" : "Rejected in app"
                                    )
                                    await reloadModerationOnly()
                                }
                            }
                        }
            }
        case .catalog:
            VStack(alignment: .leading, spacing: 12) {
                SectionLabel(text: "KATALOG")
                TextField("Suchen", text: $catalogSearch)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.appBody)
                    .foregroundStyle(Color.appText)
                    .padding(12)
                    .background(Color.appCard)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .onSubmit { Task { await reloadCatalogOnly() } }

                Picker("Status", selection: $catalogStatus) {
                    Text("Approved").tag("approved")
                    Text("Pending").tag("pending")
                    Text("Rejected").tag("rejected")
                }
                .pickerStyle(.segmented)
                .onChange(of: catalogStatus) { _, _ in Task { await reloadCatalogOnly() } }

                if catalog.isEmpty {
                    emptyState("Keine passenden Einträge.")
                } else {
                    ForEach(catalog) { item in
                        AdminQueueRow(
                            item: item,
                            onEdit: { edit(item) },
                            onBlockVoter: { voter in
                                await runAdminAction {
                                    try await supabase.setAdminVoterBlock(voter: voter, blocked: true, reason: "Blocked from catalog")
                                    await reloadCatalogOnly(reset: true)
                                }
                            }
                        ) { status in
                            await runAdminAction {
                                try await supabase.setAdminModerationStatus(
                                    itemType: item.itemType,
                                    id: item.id,
                                    status: status,
                                    reason: "Catalog action in app"
                                )
                                await reloadCatalogOnly(reset: true)
                            }
                        }
                    }
                    if canLoadMoreCatalog {
                        Button {
                            Task { await loadMoreCatalog() }
                        } label: {
                            Label("Mehr laden", systemImage: "arrow.down.circle")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(AdminActionButtonStyle(tint: Color.appAccent))
                    }
                }
            }
        case .reports:
            adminSection(title: "Reports", empty: "Keine Reports vorhanden.") {
                ForEach(reports) { report in
                    AdminReportRow(report: report) {
                        Task { await openReportedItem(report) }
                    } action: { status in
                        await runAdminAction {
                            try await supabase.resolveAdminReport(
                                id: report.id,
                                status: status,
                                note: "Resolved in app"
                            )
                            await reloadReportsOnly()
                        }
                    }
                }
            }
        case .flags:
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    SectionLabel(text: "FEATURE FLAGS")
                    Spacer()
                    Button {
                        editingFlag = nil
                        showFlagEditor = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                    .foregroundStyle(Color.appAccent)
                }

                if flags.isEmpty {
                    emptyState("Keine Feature Flags angelegt.")
                } else {
                    ForEach(flags) { flag in
                        AdminFlagRow(flag: flag) {
                            editingFlag = flag
                            showFlagEditor = true
                        }
                    }
                }
            }
        case .security:
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        SectionLabel(text: "ADMIN-ROLLEN")
                        Spacer()
                        Button {
                            showRoleEditor = true
                        } label: {
                            Image(systemName: "person.badge.plus")
                        }
                        .foregroundStyle(Color.appAccent)
                    }

                    if adminUsers.isEmpty {
                        emptyState("Keine Rollen sichtbar oder keine Super-Admin-Rechte.")
                    } else {
                        ForEach(adminUsers) { user in
                            AdminUserRoleRow(user: user) { newRole in
                                await runAdminAction {
                                    try await supabase.setAdminUserRole(userID: user.userID.uuidString, role: newRole)
                                    await reloadSecurityOnly()
                                }
                            }
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        SectionLabel(text: "BLOCKLIST")
                        Spacer()
                        Button {
                            showBlockEditor = true
                        } label: {
                            Image(systemName: "hand.raised.fill")
                        }
                        .foregroundStyle(Color.appAccent)
                    }

                    if blockedVoters.isEmpty {
                        emptyState("Keine Voter blockiert.")
                    } else {
                        ForEach(blockedVoters) { voter in
                            AdminBlockedVoterRow(voter: voter) {
                                await runAdminAction {
                                    try await supabase.setAdminVoterBlock(
                                        voter: voter.voter,
                                        blocked: false,
                                        reason: "Unblocked in app"
                                    )
                                    await reloadSecurityOnly()
                                }
                            }
                        }
                    }
                }
            }
        case .audit:
            adminSection(title: "Audit Log", empty: "Noch keine Admin-Aktionen.") {
                ForEach(audit) { entry in
                    AdminAuditRow(entry: entry)
                }
            }
        case .debug:
            AdminDebugSection()
        }
    }

    private func adminSection<Content: View>(
        title: String,
        empty: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel(text: title.uppercased())
            if isSectionEmpty {
                emptyState(empty)
            } else {
                content()
            }
        }
    }

    private var isSectionEmpty: Bool {
        switch selectedSection {
        case .moderation: return queue.isEmpty
        case .catalog:    return catalog.isEmpty
        case .reports:    return reports.isEmpty
        case .flags:      return flags.isEmpty
        case .security:   return adminUsers.isEmpty && blockedVoters.isEmpty
        case .audit:      return audit.isEmpty
        case .debug:      return false
        }
    }

    private func emptyState(_ text: String) -> some View {
        Text(text)
            .font(.appBody)
            .foregroundStyle(Color.appTextDim)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Color.appCard)
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func reloadAll() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        do {
            try await supabase.refreshAdminStatus()
            metrics = try await supabase.fetchAdminMetrics()
            queue = try await supabase.fetchAdminQueue()
            catalogOffset = 0
            catalog = try await supabase.fetchAdminContent(status: catalogStatus, search: catalogSearch, limit: 200, offset: 0)
            canLoadMoreCatalog = catalog.count == 200
            reports = try await supabase.fetchAdminReports()
            flags = try await supabase.fetchAdminFeatureFlags()
            adminUsers = (try? await supabase.fetchAdminUsers()) ?? []
            blockedVoters = (try? await supabase.fetchAdminBlockedVoters()) ?? []
            audit = try await supabase.fetchAdminAuditLog()
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func runAdminAction(_ action: @escaping () async throws -> Void) async {
        do {
            try await action()
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func reloadModerationOnly() async {
        do {
            queue = try await supabase.fetchAdminQueue()
            selectedModerationIDs = selectedModerationIDs.intersection(Set(queue.map(\.id)))
            metrics = try await supabase.fetchAdminMetrics()
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func reloadReportsOnly() async {
        do {
            reports = try await supabase.fetchAdminReports()
            metrics = try await supabase.fetchAdminMetrics()
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func reloadSecurityOnly() async {
        do {
            adminUsers = (try? await supabase.fetchAdminUsers()) ?? []
            blockedVoters = (try? await supabase.fetchAdminBlockedVoters()) ?? []
            metrics = try await supabase.fetchAdminMetrics()
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func reloadFlagsOnly() async {
        do {
            flags = try await supabase.fetchAdminFeatureFlags()
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func reloadCatalogOnly(reset: Bool = false) async {
        do {
            if reset { catalogOffset = 0 }
            catalog = try await supabase.fetchAdminContent(status: catalogStatus, search: catalogSearch, limit: 200, offset: catalogOffset)
            canLoadMoreCatalog = catalog.count == 200
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func loadMoreCatalog() async {
        do {
            let nextOffset = catalogOffset + 200
            let next = try await supabase.fetchAdminContent(status: catalogStatus, search: catalogSearch, limit: 200, offset: nextOffset)
            catalog += next
            catalogOffset = nextOffset
            canLoadMoreCatalog = next.count == 200
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func openReportedItem(_ report: AdminReport) async {
        guard let itemID = report.itemID else {
            errorText = "Dieser Report ist keinem konkreten Item zugeordnet."
            return
        }
        selectedSection = .catalog
        catalogStatus = "approved"
        catalogSearch = itemID.uuidString
        catalogOffset = 0
        await reloadCatalogOnly(reset: true)
        if catalog.isEmpty {
            catalogStatus = "pending"
            await reloadCatalogOnly(reset: true)
        }
        if catalog.isEmpty {
            catalogStatus = "rejected"
            await reloadCatalogOnly(reset: true)
        }
    }

    private func edit(_ item: AdminQueueItem) {
        if item.itemType == "drink" {
            editingDrink = item
        } else if item.itemType == "mix" {
            editingMix = item
        }
    }

    private func bulkSetModerationStatus(_ status: String) async {
        let items = queue.filter { selectedModerationIDs.contains($0.id) }
        guard !items.isEmpty else { return }
        await runAdminAction {
            for item in items {
                try await supabase.setAdminModerationStatus(
                    itemType: item.itemType,
                    id: item.id,
                    status: status,
                    reason: "Bulk \(status) in app"
                )
            }
            selectedModerationIDs.removeAll()
            await reloadModerationOnly()
        }
    }

    private func bulkBlockContributors() async {
        let voters = Set(queue
            .filter { selectedModerationIDs.contains($0.id) }
            .compactMap { $0.payload.string("moderation_voter")?.nilIfBlank })
        guard !voters.isEmpty else {
            errorText = "Für die Auswahl sind keine Einreicher sichtbar."
            return
        }
        await runAdminAction {
            for voter in voters {
                try await supabase.setAdminVoterBlock(voter: voter, blocked: true, reason: "Bulk blocked from moderation queue")
            }
            selectedModerationIDs.removeAll()
            await reloadModerationOnly()
        }
    }

    private func metricLabel(_ metric: String) -> String {
        switch metric {
        case "pending_drinks":  return "Offene Drinks"
        case "pending_mixes":   return "Offene Mixes"
        case "open_reports":    return "Reports"
        case "approved_drinks": return "Verifizierte Drinks"
        case "approved_mixes":  return "Verifizierte Mixes"
        case "blocked_voters":  return "Blockierte Voter"
        default:                return metric.replacingOccurrences(of: "_", with: " ")
        }
    }
}
