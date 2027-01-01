import SwiftUI
import SwiftData

enum QATab { case drinks, mixes }

// MARK: - QuickAddSheet
// Full-height sheet: favourites grid with BAC preview, search, category list,
// and custom brand entry at the bottom.

struct QuickAddSheet: View {

    let profile: UserProfile?
    let onAdd: (Drink) -> Void
    let onBottleDrink: ((DrinkTemplate, Double, Double, Double, Date) -> Void)?   // template, size, start, current, start time
    let onStartSipCounter: ((DrinkTemplate) -> Void)?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(SupabaseService.self) private var supabase

    @Query(sort: [SortDescriptor(\DrinkTemplate.usageCount, order: .reverse)])
    private var allTemplates: [DrinkTemplate]

    @Query private var recentDrinks: [Drink]

    @State private var searchQuery = ""
    @State private var debouncedQuery = ""
    @State private var showBottomBar = true
    @State private var showCustomEntry = false
    @State private var showMixCreator = false
    @State private var showQuickMix = false
    @State private var showBottleMode = false
    @State private var showSipPicker = false
    @State private var amountTemplate: DrinkTemplate? = nil
    @State private var selectedCategory: DrinkCategory? = nil
    @State private var showBarcodeScanner = false
    @State private var barcodeCandidate: DrinkTemplateCandidate? = nil
    @State private var isLookingUpBarcode = false
    @State private var barcodeError: String? = nil
    // Handed from one sheet to the next in its onDismiss, so a sheet is never
    // presented while the previous one is still animating away.
    @State private var scannedBarcode: String? = nil
    @State private var pendingAmountTemplate: DrinkTemplate? = nil
    @State private var customEntryName = ""
    @State private var activeTab: QATab = .drinks

    @Query(sort: [SortDescriptor(\CustomMix.createdAt, order: .reverse)])
    private var savedMixes: [CustomMix]

    init(
        profile: UserProfile?,
        onAdd: @escaping (Drink) -> Void,
        onBottleDrink: ((DrinkTemplate, Double, Double, Double, Date) -> Void)? = nil,
        onStartSipCounter: ((DrinkTemplate) -> Void)? = nil
    ) {
        self.profile = profile
        self.onAdd = onAdd
        self.onBottleDrink = onBottleDrink
        self.onStartSipCounter = onStartSipCounter
        let cutoff = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
        _recentDrinks = Query(
            filter: #Predicate<Drink> { d in d.timestamp >= cutoff }
        )
    }

    // PERF: grouped once per opening and when the list changes, not per render.
    @State private var templatesByCategory: [DrinkCategory: [DrinkTemplate]] = [:]
    private static let categoryKeys = Dictionary(uniqueKeysWithValues:
        DrinkCategory.allCases.map { ($0, DrinkTemplate.searchKey($0.localizedName)) })

    private var favourites: [DrinkTemplate] {
        DrinkTemplate.favourites(from: allTemplates, drinks: recentDrinks, limit: 6)
    }

    // PERF: capped at 50, uses debouncedQuery so we don't recompute on every keystroke.
    // Case, accents and ß/ss do not matter ("weissbier" finds "Weißbier"); from
    // three letters on the category counts too ("Bier" finds "Augustiner Helles").
    private var searchResults: [DrinkTemplate] {
        guard !debouncedQuery.isEmpty else { return [] }
        let query = DrinkTemplate.searchKey(debouncedQuery)
        // Name hits first: a category hit ("Bier" for every beer) must not push
        // "Frei-Bier Alkoholfrei" out of the 50.
        let byName = allTemplates.lazy.filter { $0.matchKey.contains(query) }
        guard query.count >= 3 else { return Array(byName.prefix(50)) }
        let byCategory = allTemplates.lazy.filter {
            !$0.matchKey.contains(query)
                && (Self.categoryKeys[$0.category] ?? "").contains(query)
        }
        return Array((Array(byName.prefix(50)) + byCategory.prefix(50)).prefix(50))
    }

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()
            VStack(spacing: 0) {
                QAHandle()

                QAHeader(title: "Drink hinzufügen") { dismiss() }
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
                    .padding(.bottom, 12)

                HStack(spacing: 8) {
                    QASearchBar(text: $searchQuery)
                    Button {
                        showBarcodeScanner = true
                    } label: {
                        Image(systemName: isLookingUpBarcode ? "rays" : "barcode.viewfinder")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(Color.appAccent)
                            .frame(width: 44, height: 44)
                            .background(Color.appCard)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.appBorder, lineWidth: 0.5))
                    }
                    .buttonStyle(.pressable)
                    .disabled(isLookingUpBarcode)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 8)

                if isLookingUpBarcode {
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                            .tint(Color.appAccent)
                        Text("Suche Produkt…")
                            .font(.appCaption)
                            .foregroundStyle(Color.appTextDim)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 8)
                    .transition(.opacity)
                }

                if searchQuery.isEmpty {
                    QATabPicker(active: $activeTab)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 8)
                }

                Divider()
                    .background(Color.appBorder)

                ZStack(alignment: .bottom) {
                    if !debouncedQuery.isEmpty || activeTab == .drinks {
                        ScrollView(showsIndicators: false) {
                            // PERF: lazy so only on-screen category sections/rows are
                            // built. With ~600 templates a plain VStack rendered every
                            // row on open, hanging the sheet for several seconds.
                            LazyVStack(spacing: 0) {
                                GeometryReader { geo in
                                    Color.clear.preference(
                                        key: QAScrollOffsetPreferenceKey.self,
                                        value: geo.frame(in: .named("qa_scroll")).minY
                                    )
                                }
                                .frame(height: 0)

                                if debouncedQuery.isEmpty {
                                    if !favourites.isEmpty {
                                        QAFavouritesSection(
                                            templates: favourites,
                                            profile: profile,
                                            onAdd: { amountTemplate = $0 }
                                        )
                                        .padding(.horizontal, 16)
                                        .padding(.top, 20)
                                    }

                                    // PERF: use pre-grouped dict to avoid O(n*k) linear scans
                                    // Before the first grouping lands: group on the spot (no empty frame).
                                    let groups = templatesByCategory.isEmpty
                                        ? Dictionary(grouping: allTemplates, by: \.category) : templatesByCategory
                                    QACategoryFilterBar(
                                        categories: DrinkCategory.allCases.filter { groups[$0] != nil },
                                        selected: $selectedCategory
                                    )
                                    .padding(.top, 16)

                                    ForEach(DrinkCategory.allCases, id: \.self) { cat in
                                        if selectedCategory == nil || selectedCategory == cat {
                                            if let items = groups[cat], !items.isEmpty {
                                                QACategorySection(
                                                    category: cat,
                                                    templates: items,
                                                    profile: profile,
                                                    onAdd: { amountTemplate = $0 }
                                                )
                                                .padding(.horizontal, 16)
                                                .padding(.top, 20)
                                            }
                                        }
                                    }
                                } else {
                                    QASearchResults(
                                        templates: searchResults,
                                        query: debouncedQuery,
                                        profile: profile,
                                        onAdd: { amountTemplate = $0 },
                                        onCustom: {
                                            customEntryName = debouncedQuery
                                            showCustomEntry = true
                                        }
                                    )
                                    .padding(.horizontal, 16)
                                    .padding(.top, 16)
                                }

                                // Fixed bottom clearance so list items are never hidden behind the bar.
                                Color.clear.frame(height: 100)
                            }
                        }
                        .coordinateSpace(name: "qa_scroll")
                        .onPreferenceChange(QAScrollOffsetPreferenceKey.self) { value in
                            // Hysteresis: different thresholds for hide vs. show prevent the feedback
                            // loop that safeAreaInset caused (layout change -> offset jump -> re-show).
                            let shouldHide = value < -40
                            let shouldShow = value > -10
                            if shouldHide && showBottomBar {
                                showBottomBar = false
                            } else if shouldShow && !showBottomBar {
                                showBottomBar = true
                            }
                        }

                        if showBottomBar {
                            QABottomBar(
                                onCustomBrand:  {
                                    customEntryName = ""
                                    showCustomEntry = true
                                },
                                onQuickMix:     { showQuickMix = true },
                                onMixCreator:   { showMixCreator = true },
                                onBottleMode:   { showBottleMode = true },
                                onSipCounter:   onStartSipCounter != nil ? { showSipPicker = true } : nil
                            )
                            .transition(.appToastBottom)
                        }
                    } else {
                        QAMixesTab(
                            savedMixes: savedMixes,
                            profile: profile,
                            onAdd: { drink in
                                onAdd(drink)
                                dismiss()
                            }
                        )
                    }
                }
                .animation(.appSpring, value: showBottomBar)
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
        // PERF: 150ms debounce -- avoids refiltering 800+ items on every keystroke
        .task(id: allTemplates.count) {
            templatesByCategory = Dictionary(grouping: allTemplates, by: \.category)
        }
        .task(id: searchQuery) {
            // The next keystroke cancels this task and the sleep throws: stop
            // here then, or every keystroke would refilter after all.
            do { try await Task.sleep(for: .milliseconds(150)) } catch { return }
            debouncedQuery = searchQuery
        }
        .sheet(isPresented: $showBottleMode) {
            BottleModeSheet(
                profile: profile,
                allTemplates: allTemplates,
                onAdd: { template, size, start, current, startTime in
                    if let cb = onBottleDrink {
                        cb(template, size, start, current, startTime)
                    } else {
                        // Fallback: create drink directly when no session callback provided
                        let ml = (start - current) * size
                        guard ml > 0 else { return }
                        let cal = template.volume > 0
                            ? Int(Double(template.calories) / template.volume * ml) : 0
                        let d = Drink(name: template.name, volume: ml, abv: template.abv,
                                      calories: cal, iconName: template.iconName,
                                      category: template.category, timestamp: startTime,
                                      templateID: template.id)
                        template.usageCount += 1
                        BottleMemory.save(level: current, size: size, for: template.id)
                        onAdd(d)
                    }
                    dismiss()
                }
            )
        }
        .sheet(isPresented: $showSipPicker) {
            SipTemplatePicker(allTemplates: allTemplates) { template in
                showSipPicker = false
                onStartSipCounter?(template)
                dismiss()
            }
        }
        .sheet(isPresented: $showQuickMix) {
            QuickMixSheet(profile: profile) { drink in
                onAdd(drink)
                dismiss()
            }
        }
        .sheet(isPresented: $showMixCreator) {
            MixCreatorSheet(profile: profile) { drink in
                onAdd(drink)
                dismiss()
            }
        }
        .sheet(isPresented: $showCustomEntry, onDismiss: presentPendingAmount) {
            CustomBrandSheet(initialName: customEntryName) { name, volume, abv, category in
                let cal = Int(volume * abv / 100.0 * 0.789 * 7.1)
                let template = DrinkTemplate(
                    name: name,
                    category: category,
                    volume: volume,
                    abv: abv,
                    calories: cal,
                    isCustom: true
                )
                context.insert(template)
                context.saveLogged()
                pendingAmountTemplate = template
            }
        }
        .sheet(item: $amountTemplate) { template in
            AmountInputSheet(template: template, profile: profile) { drink in
                onAdd(drink)
                dismiss()
            }
        }
        .fullScreenCover(isPresented: $showBarcodeScanner, onDismiss: lookUpScannedBarcode) {
            BarcodeScannerView(
                onBarcodeDetected: { code in
                    scannedBarcode = code
                    showBarcodeScanner = false
                },
                onCancel: { showBarcodeScanner = false }
            )
        }
        .sheet(isPresented: Binding(
            get: { barcodeCandidate != nil },
            set: { if !$0 { barcodeCandidate = nil } }
        ), onDismiss: presentPendingAmount) {
            if let candidate = barcodeCandidate {
                BarcodeCandidateSheet(candidate: candidate) { name, vol, abv, category in
                    let safeVolume = BarcodeService.sanitizedVolumeML(vol)
                    let safeABV = BarcodeService.sanitizedABV(abv)
                    let safeCategory = BarcodeService.sanitizedCategory(category, abv: safeABV)
                    let cal = Int(safeVolume * safeABV / 100.0 * 0.789 * 7.1)
                    let template = DrinkTemplate(
                        name: name, category: safeCategory,
                        volume: safeVolume, abv: safeABV, calories: cal, isCustom: true
                    )
                    template.barcode = candidate.barcode
                    context.insert(template)
                    context.saveLogged()
                    // Upload to community DB so other users benefit from this
                    // scan (also for products entered fully by hand), with the
                    // package size, never the amount drunk.
                    let capturedBarcode = candidate.barcode
                    Task {
                        try? await supabase.contributeDrink(
                            name:     name,
                            category: safeCategory,
                            volume:   safeVolume,
                            abv:      safeABV,
                            calories: cal,
                            iconName: safeCategory.symbolName,
                            barcode:  capturedBarcode
                        )
                    }
                    pendingAmountTemplate = template
                    barcodeCandidate = nil
                }
            }
        }
        .alert("Barcode-Fehler", isPresented: Binding(
            get: { barcodeError != nil },
            set: { if !$0 { barcodeError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(barcodeError ?? "")
        }
    }

    // Product confirmed (barcode or own brand): now how much of it is drunk
    // and since when. Runs in the product sheet's onDismiss.
    private func presentPendingAmount() {
        guard let template = pendingAmountTemplate else { return }
        pendingAmountTemplate = nil
        amountTemplate = template
    }

    private func localBarcodeTemplate(_ barcode: String) -> DrinkTemplate? {
        allTemplates.first { $0.barcode == barcode }
    }

    // Runs once the scanner is gone. A product known on this device goes
    // straight to the amount sheet; otherwise community DB, then Open Food
    // Facts, then manual entry, each confirmed in the product sheet.
    private func lookUpScannedBarcode() {
        guard let code = scannedBarcode else { return }
        scannedBarcode = nil
        if let local = localBarcodeTemplate(code) {
            amountTemplate = local
            return
        }
        barcodeError = nil
        withAnimation(.appSnappy) { isLookingUpBarcode = true }
        Task {
            defer { withAnimation(.appSnappy) { isLookingUpBarcode = false } }
            do {
                // Community DB (grows with each scan).
                if let row = try? await supabase.lookupCommunityBarcode(code) {
                    barcodeCandidate = DrinkTemplateCandidate(
                        name:     row.name,
                        abv:      row.abv,
                        barcode:  row.barcode,
                        volume:   row.volume,
                        category: DrinkCategory(rawValue: row.category) ?? (row.abv > 0 ? .beer : .softDrink),
                        source: .community
                    )
                    return
                }
                if let candidate = try await BarcodeService.lookup(barcode: code) {
                    barcodeCandidate = candidate
                } else {
                    // Not in any database: let the user enter it by hand. The
                    // manual entry carries the scanned barcode and feeds the
                    // community DB, so the app learns products that exist
                    // nowhere else.
                    barcodeCandidate = DrinkTemplateCandidate(
                        name: "", abv: 0, barcode: code,
                        volume: 330, category: .softDrink,
                        foundInDatabase: false,
                        source: .manual
                    )
                }
            } catch {
                barcodeError = "Netzwerkfehler beim Barcode-Lookup."
            }
        }
    }
}

// MARK: - Preview

#Preview("QuickAdd") {
    let controller = PersistenceController.preview
    let profile = try? controller.container.mainContext.fetch(
        FetchDescriptor<UserProfile>()
    ).first
    return QuickAddSheet(profile: profile) { _ in }
        .modelContainer(controller.container)
        .preferredColorScheme(.dark)
}

#Preview("Eigene Marke") {
    let controller = PersistenceController.preview
    let profile = try? controller.container.mainContext.fetch(
        FetchDescriptor<UserProfile>()
    ).first
    return CustomBrandSheet(initialName: "") { _, _, _, _ in }
        .modelContainer(controller.container)
        .preferredColorScheme(.dark)
}
