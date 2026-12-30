import SwiftUI

// Split out of AdminView.swift unchanged; only `private` on the
// top-level declarations other files need was dropped.

struct AdminBulkActionBar: View {
    let selectedCount: Int
    let allSelected: Bool
    let toggleAll: () -> Void
    let approve: () -> Void
    let reject: () -> Void
    let block: () -> Void
    @State private var pendingDestructiveAction: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button {
                    toggleAll()
                } label: {
                    Label(allSelected ? "Auswahl leeren" : "Alle wählen", systemImage: allSelected ? "checkmark.circle.fill" : "circle")
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.appAccent)

                Spacer()

                Text("\(selectedCount) ausgewählt")
                    .font(.appMicro)
                    .foregroundStyle(Color.appTextMuted)
            }

            if selectedCount > 0 {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 132), spacing: 10)], spacing: 10) {
                    Button { approve() } label: {
                        Label("Bulk freigeben", systemImage: "checkmark.circle.fill")
                    }
                    .buttonStyle(AdminActionButtonStyle(tint: Color.statusGreen))

                    Button { pendingDestructiveAction = "reject" } label: {
                        Label("Bulk ablehnen", systemImage: "xmark.circle.fill")
                    }
                    .buttonStyle(AdminActionButtonStyle(tint: Color.statusRed))

                    Button { pendingDestructiveAction = "block" } label: {
                        Label("Einreicher sperren", systemImage: "hand.raised.fill")
                    }
                    .buttonStyle(AdminActionButtonStyle(tint: Color.statusRed))
                }
            }
        }
        .adminCard()
        .confirmationDialog(
            "Bulk-Aktion ausführen?",
            isPresented: Binding(
                get: { pendingDestructiveAction != nil },
                set: { if !$0 { pendingDestructiveAction = nil } }
            ),
            titleVisibility: .visible
        ) {
            if pendingDestructiveAction == "reject" {
                Button("\(selectedCount) Einträge ablehnen", role: .destructive) {
                    pendingDestructiveAction = nil
                    reject()
                }
            }
            if pendingDestructiveAction == "block" {
                Button("Einreicher sperren", role: .destructive) {
                    pendingDestructiveAction = nil
                    block()
                }
            }
            Button("Abbrechen", role: .cancel) { pendingDestructiveAction = nil }
        } message: {
            Text("Diese Aktion betrifft \(selectedCount) ausgewählte Einträge.")
        }
    }
}

struct AdminQueueRow: View {
    let item: AdminQueueItem
    var isSelected: Bool = false
    var toggleSelection: (() -> Void)? = nil
    let onEdit: (() -> Void)?
    let onBlockVoter: (String) async -> Void
    let action: (String) async -> Void
    @State private var pendingStatus: String?
    @State private var pendingBlockedVoter: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                if let toggleSelection {
                    Button(action: toggleSelection) {
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(isSelected ? Color.appAccent : Color.appTextMuted)
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.plain)
                }
                Image(systemName: item.itemType == "drink" ? "barcode.viewfinder" : "wineglass")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Color.appAccent)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title)
                        .font(.appBodyBold)
                        .foregroundStyle(Color.appText)
                    Text(item.subtitle)
                        .font(.appCaption)
                        .foregroundStyle(Color.appTextDim)
                    if let warning = plausibilityWarning {
                        Label(warning, systemImage: "exclamationmark.triangle.fill")
                            .font(.appMicro)
                            .foregroundStyle(Color.statusYellow)
                    }
                    Text("\(item.status) · \(item.confirmedCount) Stimmen · \(item.createdAt.formatted(.dateTime.day().month().hour().minute()))")
                        .font(.appMicro)
                        .foregroundStyle(Color.appTextMuted)
                    if let moderationVoter {
                        Text("Einreicher \(shortID(moderationVoter))")
                            .font(.appMicro)
                            .foregroundStyle(Color.appTextMuted)
                            .textSelection(.enabled)
                    }
                }
                Spacer()
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 132), spacing: 10)], spacing: 10) {
                if item.status != "approved" {
                    Button { Task { await action("approved") } } label: {
                        Label("Freigeben", systemImage: "checkmark.circle.fill")
                    }
                        .buttonStyle(AdminActionButtonStyle(tint: Color.statusGreen))
                }
                if item.status == "approved" {
                    Button { pendingStatus = "pending" } label: {
                        Label("Zur Prüfung", systemImage: "pause.circle")
                    }
                    .buttonStyle(AdminActionButtonStyle(tint: Color.appAccent))
                    Button { pendingStatus = "rejected" } label: {
                        Label("Sperren", systemImage: "xmark.octagon.fill")
                    }
                    .buttonStyle(AdminActionButtonStyle(tint: Color.statusRed))
                } else if item.status == "pending" {
                    Button { Task { await action("rejected") } } label: {
                        Label("Ablehnen", systemImage: "xmark.circle.fill")
                    }
                    .buttonStyle(AdminActionButtonStyle(tint: Color.statusRed))
                } else {
                    Button { Task { await action("pending") } } label: {
                        Label("Pending", systemImage: "arrow.uturn.backward.circle")
                    }
                    .buttonStyle(AdminActionButtonStyle(tint: Color.appAccent))
                }
                if let onEdit {
                    Button { onEdit() } label: {
                        Label("Edit", systemImage: "pencil")
                    }
                        .buttonStyle(AdminActionButtonStyle(tint: Color.appTextDim))
                }
                if let moderationVoter {
                    Button { pendingBlockedVoter = moderationVoter } label: {
                        Label("Einreicher sperren", systemImage: "hand.raised.fill")
                    }
                    .buttonStyle(AdminActionButtonStyle(tint: Color.statusRed))
                }
            }
        }
        .adminCard()
        .confirmationDialog(
            "Live-Eintrag entfernen?",
            isPresented: Binding(
                get: { pendingStatus != nil },
                set: { if !$0 { pendingStatus = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let pendingStatus {
                Button(pendingStatus == "rejected" ? "Sperren" : "Zur Prüfung setzen", role: pendingStatus == "rejected" ? .destructive : nil) {
                    Task {
                        await action(pendingStatus)
                        self.pendingStatus = nil
                    }
                }
            }
            Button("Abbrechen", role: .cancel) { pendingStatus = nil }
        } message: {
            Text("Dieser Eintrag ist aktuell live und kann in BAC-Berechnungen verwendet werden.")
        }
        .confirmationDialog(
            "Einreicher sperren?",
            isPresented: Binding(
                get: { pendingBlockedVoter != nil },
                set: { if !$0 { pendingBlockedVoter = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let pendingBlockedVoter {
                Button("Einreicher sperren", role: .destructive) {
                    Task {
                        await onBlockVoter(pendingBlockedVoter)
                        self.pendingBlockedVoter = nil
                    }
                }
            }
            Button("Abbrechen", role: .cancel) { pendingBlockedVoter = nil }
        } message: {
            Text(pendingBlockedVoter.map { "Voter: \(shortID($0))" } ?? "")
        }
    }

    private var moderationVoter: String? {
        item.payload.string("moderation_voter")?.nilIfBlank
    }

    private var plausibilityWarning: String? {
        guard item.itemType == "drink",
              let category = item.payload.string("category"),
              let abv = item.payload.double("abv"),
              !isPlausible(category: category, abv: abv)
        else { return nil }
        return "ABV passt nicht zur Kategorie"
    }
}

struct AdminReportRow: View {
    let report: AdminReport
    let openItem: () -> Void
    let action: (String) async -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(report.reason)
                    .font(.appBodyBold)
                    .foregroundStyle(Color.appText)
                Spacer()
                Text(report.status)
                    .font(.appMicro)
                    .foregroundStyle(Color.appAccent)
            }
            Text(reportMeta)
                .font(.appCaption)
                .foregroundStyle(Color.appTextDim)
            Text(report.details.displayText)
                .font(.appMicro)
                .foregroundStyle(Color.appTextMuted)
                .lineLimit(3)

            if report.status == "open" {
                HStack(spacing: 10) {
                    if report.itemID != nil {
                        Button { openItem() } label: {
                            Label("Zum Item", systemImage: "arrow.right.circle")
                        }
                        .buttonStyle(AdminActionButtonStyle(tint: Color.appAccent))
                    }
                    Button("Erledigt") { Task { await action("resolved") } }
                        .buttonStyle(AdminActionButtonStyle(tint: Color.statusGreen))
                    Button("Verwerfen") { Task { await action("dismissed") } }
                        .buttonStyle(AdminActionButtonStyle(tint: Color.appTextMuted))
                }
            }
        }
        .adminCard()
    }

    private var reportMeta: String {
        let date = report.createdAt.formatted(.dateTime.day().month().hour().minute())
        if let itemID = report.itemID {
            return "\(report.itemType) · \(shortID(itemID.uuidString)) · \(date)"
        }
        return "\(report.itemType) · \(date)"
    }
}

struct AdminFlagRow: View {
    let flag: AdminFeatureFlag
    let edit: () -> Void

    var body: some View {
        Button(action: edit) {
            HStack(spacing: 12) {
                Image(systemName: flag.enabled ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(flag.enabled ? Color.statusGreen : Color.appTextMuted)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 4) {
                    Text(flag.key)
                        .font(.appBodyBold)
                        .foregroundStyle(Color.appText)
                    Text(flag.description.isEmpty ? flag.value.displayText : flag.description)
                        .font(.appCaption)
                        .foregroundStyle(Color.appTextDim)
                        .lineLimit(2)
                    Text("\(flag.isPublic ? "public" : "internal") · \(flag.updatedAt.formatted(.dateTime.day().month().hour().minute()))")
                        .font(.appMicro)
                        .foregroundStyle(Color.appTextMuted)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.appTextMuted)
            }
        }
        .buttonStyle(.plain)
        .adminCard()
    }
}

struct AdminAuditRow: View {
    let entry: AdminAuditEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(entry.action)
                .font(.appBodyBold)
                .foregroundStyle(Color.appText)
            Text([entry.itemType, entry.itemID.map { shortID($0.uuidString) }].compactMap { $0 }.joined(separator: " · "))
                .font(.appCaption)
                .foregroundStyle(Color.appTextDim)
                .textSelection(.enabled)
            if let note = entry.note, !note.isEmpty {
                Text(note)
                    .font(.appMicro)
                    .foregroundStyle(Color.appTextMuted)
            }
            if let diffText {
                Text(diffText)
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundStyle(Color.appTextMuted)
                    .lineLimit(4)
                    .textSelection(.enabled)
            }
            Text(entry.createdAt.formatted(.dateTime.day().month().hour().minute()))
                .font(.appMicro)
                .foregroundStyle(Color.appTextMuted)
        }
        .adminCard()
    }

    private var diffText: String? {
        let before = entry.before?.displayText
        let after = entry.after?.displayText
        guard before != nil || after != nil else { return nil }
        return "Vorher: \(before ?? "null")\nNachher: \(after ?? "null")"
    }
}

struct AdminUserRoleRow: View {
    let user: AdminUserRole
    let setRole: (String) async -> Void
    @State private var pendingRole: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(shortID(user.userID.uuidString))
                .font(.system(.caption, design: .monospaced, weight: .semibold))
                .foregroundStyle(Color.appText)
                .textSelection(.enabled)
            Text("\(user.role) · \(user.createdAt.formatted(.dateTime.day().month().hour().minute()))")
                .font(.appCaption)
                .foregroundStyle(Color.appTextDim)

            Menu {
                ForEach(["super_admin", "moderator", "support", "readonly", "none"], id: \.self) { role in
                    Button(role == "none" ? "Entfernen" : role) {
                        pendingRole = role
                    }
                }
            } label: {
                Label("Rolle ändern", systemImage: "person.badge.key")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(AdminActionButtonStyle(tint: Color.appAccent))
        }
        .adminCard()
        .confirmationDialog(
            "Admin-Rolle ändern?",
            isPresented: Binding(
                get: { pendingRole != nil },
                set: { if !$0 { pendingRole = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let pendingRole {
                Button(confirmTitle(for: pendingRole), role: pendingRole == "none" ? .destructive : nil) {
                    Task {
                        await setRole(pendingRole)
                        self.pendingRole = nil
                    }
                }
            }
            Button("Abbrechen", role: .cancel) { pendingRole = nil }
        } message: {
            Text("Ziel: \(shortID(user.userID.uuidString))")
        }
    }

    private func confirmTitle(for role: String) -> String {
        switch role {
        case "super_admin": return "Super-Admin wirklich vergeben"
        case "none": return "Admin wirklich entfernen"
        default: return "Auf \(role) setzen"
        }
    }
}

struct AdminBlockedVoterRow: View {
    let voter: AdminBlockedVoter
    let unblock: () async -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(shortID(voter.voter))
                .font(.system(.caption, design: .monospaced, weight: .semibold))
                .foregroundStyle(Color.appText)
                .textSelection(.enabled)
            Text(voter.reason.isEmpty ? "Kein Grund" : voter.reason)
                .font(.appCaption)
                .foregroundStyle(Color.appTextDim)
            Button("Entsperren") { Task { await unblock() } }
                .buttonStyle(AdminActionButtonStyle(tint: Color.statusGreen))
        }
        .adminCard()
    }
}
