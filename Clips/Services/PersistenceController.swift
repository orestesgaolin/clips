import CoreData

final class PersistenceController {
    static let shared = PersistenceController()

    /// Loaded once, a second copy of the model would make the entity of
    /// `ClipboardEntry` ambiguous when more than one container exists.
    private static let model: NSManagedObjectModel = {
        guard let url = Bundle(for: ClipboardEntry.self).url(forResource: "Clips", withExtension: "momd"),
              let model = NSManagedObjectModel(contentsOf: url)
        else { fatalError("Core Data model is missing from the bundle") }
        return model
    }()

    let container: NSPersistentContainer

    /// `inMemory` keeps the store out of the user's history, for tests.
    init(inMemory: Bool = false) {
        container = NSPersistentContainer(name: "Clips", managedObjectModel: Self.model)
        if inMemory {
            container.persistentStoreDescriptions.first?.url = URL(fileURLWithPath: "/dev/null")
        }
        container.loadPersistentStores { _, error in
            if let error {
                fatalError("Core Data store failed to load: \(error)")
            }
        }
        container.viewContext.automaticallyMergesChangesFromParent = true
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
    }

    var context: NSManagedObjectContext {
        container.viewContext
    }

    func save() {
        let ctx = context
        guard ctx.hasChanges else { return }
        do {
            try ctx.save()
        } catch {
            print("Core Data save error: \(error)")
        }
    }
}
