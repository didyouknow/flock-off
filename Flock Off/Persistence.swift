// PRD: Persistence — SwiftData / CloudKit stack (placeholder)
// Purpose: Provide a persistence controller. Use SQLite locally; plan for CloudKit sync in production.
// Scope: Minimal Core Data-style container for scaffolding. Replace with SwiftData when models are defined.

import Foundation
import CoreData

final class PersistenceController {
    static let shared = PersistenceController()
    let container: NSPersistentContainer

    private init(inMemory: Bool = false) {
        container = NSPersistentContainer(name: "FlockOffModel")
        if inMemory {
            container.persistentStoreDescriptions.first?.url = URL(fileURLWithPath: "/dev/null")
        }
        container.loadPersistentStores { _, error in
            if let error = error {
                fatalError("Unresolved error: \(error)")
            }
        }
        container.viewContext.automaticallyMergesChangesFromParent = true
    }
}
