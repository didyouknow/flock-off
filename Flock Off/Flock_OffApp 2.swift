// PRD: Flock Off — Purpose & Guardrails
// Goal: Enable lawful civic participation around surveillance tech (e.g., ALPR). Provide discovery of public meetings, transparency via crowdsourced map pins, and community discussion.
// Non-Goals: No evasion of law enforcement; no tampering/vandalism advice. No doxxing, spamming, or harassment features.

import CoreData
import SwiftUI

struct Flock_OffApp_Alt: App {
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // Configure global appearance, feature flags, etc.
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, PersistenceController.shared.container.viewContext)
        }
    }
}

