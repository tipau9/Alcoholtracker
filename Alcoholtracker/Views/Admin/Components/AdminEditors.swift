import SwiftUI

// Split out of AdminView.swift unchanged; only `private` on the
// top-level declarations other files need was dropped.

struct AdminFlagEditor: View {
    let flag: AdminFeatureFlag?
    let save: (String, Bool, Bool, String, String) async throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var key: String
    @State private var enabled: Bool
    @State private var isPublic: Bool
    @State private var value: String
    @State private var description: String
    @State private var errorText: String?
    @State private var isSaving = false
    @State private var showSaveConfirmation = false

    init(flag: AdminFeatureFlag?, save: @escaping (String, Bool, Bool, String, String) async throws -> Void) {
        self.flag = flag
        self.save = save
        _key = State(initialValue: flag?.key ?? "")
        _enabled = State(initialValue: flag?.enabled ?? false)
        _isPublic = State(initialValue: flag?.isPublic ?? false)
        _value = State(initialValue: flag?.value.displayText ?? "{}")
        _description = State(initialValue: flag?.description ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Flag") {
                    TextField("key", text: $key)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Toggle("Aktiv", isOn: $enabled)
                    Toggle("Öffentlich lesbar", isOn: $isPublic)
                    TextField("Beschreibung", text: $description, axis: .vertical)
                    TextField("JSON-Wert", text: $value, axis: .vertical)
                        .font(.system(.body, design: .monospaced))
                        .lineLimit(4...8)
                }
            }
            .navigationTitle(flag == nil ? "Flag anlegen" : "Flag bearbeiten")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") {
                        if needsConfirmation {
                            showSaveConfirmation = true
                        } else {
                            Task { await commit() }
                        }
                    }
                    .disabled(key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSaving)
                }
            }
            .confirmationDialog(
                "Feature Flag ändern?",
                isPresented: $showSaveConfirmation,
                titleVisibility: .visible
            ) {
                Button("Änderung speichern", role: isPublic ? nil : .destructive) {
                    Task { await commit() }
                }
                Button("Abbrechen", role: .cancel) {}
            } message: {
                Text("Diese Änderung kann sofort alle Clients betreffen.")
            }
            .alert("Flag konnte nicht gespeichert werden", isPresented: Binding(
                get: { errorText != nil },
                set: { if !$0 { errorText = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorText ?? "")
            }
        }
    }

    private var needsConfirmation: Bool {
        guard let flag else { return enabled || isPublic }
        return flag.enabled != enabled || flag.isPublic != isPublic
    }

    private func commit() async {
        guard !isSaving else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            try await save(key.trimmingCharacters(in: .whitespacesAndNewlines), enabled, isPublic, value, description)
            dismiss()
        } catch {
            errorText = error.localizedDescription
        }
    }
}

struct AdminDrinkEditor: View {
    let item: AdminQueueItem
    let save: (String, String, Double, Double, Int, String?) async throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var category: String
    @State private var volume: String
    @State private var abv: String
    @State private var calories: String
    @State private var iconName: String
    @State private var errorText: String?
    @State private var isSaving = false

    init(
        item: AdminQueueItem,
        save: @escaping (String, String, Double, Double, Int, String?) async throws -> Void
    ) {
        self.item = item
        self.save = save
        _name = State(initialValue: item.payload.string("name") ?? item.title)
        _category = State(initialValue: item.payload.string("category") ?? "other")
        _volume = State(initialValue: item.payload.numberString("volume") ?? "")
        _abv = State(initialValue: item.payload.numberString("abv") ?? "")
        _calories = State(initialValue: item.payload.intString("calories") ?? "0")
        _iconName = State(initialValue: item.payload.string("icon_name") ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Drink") {
                    TextField("Name", text: $name)
                    Picker("Kategorie", selection: $category) {
                        ForEach(DrinkCategory.allCases, id: \.rawValue) { category in
                            Text(category.localizedName).tag(category.rawValue)
                        }
                    }
                    TextField("Volumen ml", text: $volume)
                        .keyboardType(.decimalPad)
                    TextField("ABV %", text: $abv)
                        .keyboardType(.decimalPad)
                    TextField("Kalorien", text: $calories)
                        .keyboardType(.numberPad)
                    TextField("Icon", text: $iconName)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
            }
            .navigationTitle("Drink korrigieren")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") { Task { await commit() } }
                        .disabled(!isValid || isSaving)
                }
            }
            .alert("Drink konnte nicht gespeichert werden", isPresented: Binding(
                get: { errorText != nil },
                set: { if !$0 { errorText = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorText ?? "")
            }
        }
    }

    private var isValid: Bool {
        parsedVolume != nil && parsedABV != nil && parsedCalories != nil
            && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var parsedVolume: Double? {
        Double(volume.replacingOccurrences(of: ",", with: ".")).flatMap { $0 > 0 ? $0 : nil }
    }

    private var parsedABV: Double? {
        Double(abv.replacingOccurrences(of: ",", with: ".")).flatMap { (0...100).contains($0) ? $0 : nil }
    }

    private var parsedCalories: Int? {
        Int(calories).flatMap { $0 >= 0 ? $0 : nil }
    }

    private func commit() async {
        guard !isSaving, let parsedVolume, let parsedABV, let parsedCalories else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            try await save(
                name.trimmingCharacters(in: .whitespacesAndNewlines),
                category,
                parsedVolume,
                parsedABV,
                parsedCalories,
                iconName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : iconName
            )
            dismiss()
        } catch {
            errorText = error.localizedDescription
        }
    }
}

struct AdminMixEditor: View {
    let item: AdminQueueItem
    let save: (String, Any, Double, Double, Int) async throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var ingredients: String
    @State private var totalVolume: String
    @State private var totalABV: String
    @State private var calories: String
    @State private var errorText: String?
    @State private var isSaving = false

    init(
        item: AdminQueueItem,
        save: @escaping (String, Any, Double, Double, Int) async throws -> Void
    ) {
        self.item = item
        self.save = save
        _name = State(initialValue: item.payload.string("name") ?? item.title)
        _ingredients = State(initialValue: item.payload.value("ingredients")?.displayText ?? "[]")
        _totalVolume = State(initialValue: item.payload.numberString("total_volume") ?? "")
        _totalABV = State(initialValue: item.payload.numberString("total_abv") ?? "")
        _calories = State(initialValue: item.payload.intString("calories") ?? "0")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Mix") {
                    TextField("Name", text: $name)
                    TextField("Zutaten JSON", text: $ingredients, axis: .vertical)
                        .font(.system(.body, design: .monospaced))
                        .lineLimit(5...12)
                    TextField("Gesamtvolumen ml", text: $totalVolume)
                        .keyboardType(.decimalPad)
                    TextField("Gesamt-ABV %", text: $totalABV)
                        .keyboardType(.decimalPad)
                    TextField("Kalorien", text: $calories)
                        .keyboardType(.numberPad)
                }
            }
            .navigationTitle("Mix korrigieren")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") { Task { await commit() } }
                        .disabled(!isValid || isSaving)
                }
            }
            .alert("Mix konnte nicht gespeichert werden", isPresented: Binding(
                get: { errorText != nil },
                set: { if !$0 { errorText = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorText ?? "")
            }
        }
    }

    private var parsedVolume: Double? {
        Double(totalVolume.replacingOccurrences(of: ",", with: ".")).flatMap { $0 > 0 ? $0 : nil }
    }

    private var parsedABV: Double? {
        Double(totalABV.replacingOccurrences(of: ",", with: ".")).flatMap { (0...100).contains($0) ? $0 : nil }
    }

    private var parsedCalories: Int? {
        Int(calories).flatMap { $0 >= 0 ? $0 : nil }
    }

    private var parsedIngredients: Any? {
        guard let data = ingredients.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data),
              let array = object as? [Any],
              !array.isEmpty,
              array.count <= 50
        else { return nil }
        return array
    }

    private var isValid: Bool {
        parsedVolume != nil && parsedABV != nil && parsedCalories != nil && parsedIngredients != nil
            && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func commit() async {
        guard !isSaving,
              let parsedIngredients,
              let parsedVolume,
              let parsedABV,
              let parsedCalories
        else {
            errorText = "Bitte prüfe Name, Zutaten, Volumen, ABV und Kalorien."
            return
        }
        isSaving = true
        defer { isSaving = false }
        do {
            try await save(
                name.trimmingCharacters(in: .whitespacesAndNewlines),
                parsedIngredients,
                parsedVolume,
                parsedABV,
                parsedCalories
            )
            dismiss()
        } catch {
            errorText = error.localizedDescription
        }
    }
}

extension JSONValue {
    func string(_ key: String) -> String? {
        guard case .object(let object) = self, case .string(let value)? = object[key] else { return nil }
        return value
    }

    func value(_ key: String) -> JSONValue? {
        guard case .object(let object) = self else { return nil }
        return object[key]
    }

    func double(_ key: String) -> Double? {
        guard case .object(let object) = self, let value = object[key] else { return nil }
        switch value {
        case .number(let number):
            return number
        case .string(let string):
            return Double(string.replacingOccurrences(of: ",", with: "."))
        default:
            return nil
        }
    }

    func numberString(_ key: String) -> String? {
        guard case .object(let object) = self, let value = object[key] else { return nil }
        switch value {
        case .number(let number):
            return String(format: "%.2f", number).replacingOccurrences(of: ".00", with: "")
        case .string(let string):
            return string
        default:
            return nil
        }
    }

    func intString(_ key: String) -> String? {
        guard case .object(let object) = self, let value = object[key] else { return nil }
        switch value {
        case .number(let number):
            return "\(Int(number.rounded()))"
        case .string(let string):
            return string
        default:
            return nil
        }
    }
}

struct AdminRoleEditor: View {
    let save: (String, String) async throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var userID = ""
    @State private var role = "readonly"
    @State private var errorText: String?
    @State private var isSaving = false
    @State private var showRoleConfirmation = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Admin-Rolle") {
                    TextField("User UUID", text: $userID)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Picker("Rolle", selection: $role) {
                        ForEach(["super_admin", "moderator", "support", "readonly", "none"], id: \.self) {
                            Text($0).tag($0)
                        }
                    }
                }
            }
            .navigationTitle("Rolle setzen")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") {
                        if role == "super_admin" || role == "none" {
                            showRoleConfirmation = true
                        } else {
                            Task { await commit() }
                        }
                    }
                        .disabled(UUID(uuidString: userID.trimmingCharacters(in: .whitespacesAndNewlines)) == nil || isSaving)
                }
            }
            .confirmationDialog(
                "Admin-Rolle setzen?",
                isPresented: $showRoleConfirmation,
                titleVisibility: .visible
            ) {
                Button(role == "none" ? "Admin entfernen" : "Super-Admin vergeben", role: role == "none" ? .destructive : nil) {
                    Task { await commit() }
                }
                Button("Abbrechen", role: .cancel) {}
            } message: {
                Text("Ziel: \(shortID(userID.trimmingCharacters(in: .whitespacesAndNewlines)))")
            }
            .alert("Rolle konnte nicht gespeichert werden", isPresented: Binding(
                get: { errorText != nil },
                set: { if !$0 { errorText = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorText ?? "")
            }
        }
    }

    private func commit() async {
        guard !isSaving else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            try await save(userID.trimmingCharacters(in: .whitespacesAndNewlines), role)
            dismiss()
        } catch {
            errorText = error.localizedDescription
        }
    }
}

struct AdminBlockEditor: View {
    let save: (String, String) async throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var voter = ""
    @State private var reason = ""
    @State private var errorText: String?
    @State private var isSaving = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Voter blockieren") {
                    TextField("Voter/User/IP-Fingerprint", text: $voter)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Grund", text: $reason, axis: .vertical)
                }
            }
            .navigationTitle("Blockieren")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") { Task { await commit() } }
                        .disabled(voter.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSaving)
                }
            }
            .alert("Block konnte nicht gespeichert werden", isPresented: Binding(
                get: { errorText != nil },
                set: { if !$0 { errorText = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorText ?? "")
            }
        }
    }

    private func commit() async {
        guard !isSaving else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            try await save(
                voter.trimmingCharacters(in: .whitespacesAndNewlines),
                reason.trimmingCharacters(in: .whitespacesAndNewlines)
            )
            dismiss()
        } catch {
            errorText = error.localizedDescription
        }
    }
}
