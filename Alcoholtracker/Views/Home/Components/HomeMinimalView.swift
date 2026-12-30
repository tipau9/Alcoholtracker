import SwiftUI
import SwiftData
import Charts
import UIKit

// Split out of HomeView.swift unchanged; only `private` on the top-level
// types was dropped so the files can see each other.

// MARK: - Minimal Mode

struct MinimalHomeView: View {
    let session: SessionViewModel
    @Binding var showAddDrink: Bool
    let skin: StatusSkin

    @Query private var profiles: [UserProfile]
    @Environment(\.modelContext) private var context
    private var profile: UserProfile? { profiles.first }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            VStack(spacing: 0) {
                Spacer()

                VStack(spacing: 16) {
                    HStack(alignment: .lastTextBaseline, spacing: 4) {
                        Text(session.currentBAC.bacFormatted)
                            .font(.system(size: 130, weight: .ultraLight, design: .serif))
                            .foregroundStyle(Color.appText)
                            .monospacedDigit()
                            // Long-press to exit minimal mode without needing Settings
                            .contextMenu {
                                Button(action: switchToDetailed) {
                                    Label("Detaillierter Modus", systemImage: "slider.horizontal.3")
                                }
                                Button {
                                    showAddDrink = true
                                } label: {
                                    Label("Drink hinzufügen", systemImage: "plus")
                                }
                            }

                        Text("‰")
                            .font(.system(size: 36, weight: .ultraLight, design: .serif))
                            .foregroundStyle(Color.appTextDim)
                    }

                    StatusPill(status: session.bacStatus, skin: skin)
                }

                Spacer()

                PrimaryButton(title: "Drink hinzufügen", icon: "plus") {
                    showAddDrink = true
                }
                .padding(.horizontal, 32)
                .padding(.bottom, 48)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Small exit button in corner as always-visible affordance
            Button(action: switchToDetailed) {
                Image(systemName: "rectangle.expand.diagonal")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color.appTextMuted)
                    .frame(width: 32, height: 32)
                    .background(Color.appCard.opacity(0.8))
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(Color.appBorder, lineWidth: 0.5))
            }
            .buttonStyle(.plain)
            .padding(.trailing, 20)
            .padding(.bottom, 110)
        }
    }

    private func switchToDetailed() {
        profile?.homeStyle = .detailed
        context.saveLogged()
    }
}
