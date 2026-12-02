import Combine
import CoreData

enum PersistenceControllerError: Error {
  case directoryAccessFailed
  case storeLoadFailed(Error)
}

class PersistenceController: ObservableObject {
  static let shared = PersistenceController()

  /// Static model to prevent duplicate entity registration across bundles
  private static let managedObjectModel: NSManagedObjectModel = {
    guard let modelURL = Bundle.main.url(forResource: "APGIExplorer", withExtension: "momd"),
          let model = NSManagedObjectModel(contentsOf: modelURL) else {
      fatalError("Failed to load Core Data model from main bundle")
    }
    return model
  }()

  let container: NSPersistentContainer
  private let deletionLock = NSLock()
  private var deletionGeneration = 0
  private var deletionInProgress = false

  func beginPersonalDataDeletion() {
    deletionLock.lock()
    deletionGeneration += 1
    deletionInProgress = true
    deletionLock.unlock()
  }

  func endPersonalDataDeletion() {
    deletionLock.lock()
    deletionInProgress = false
    deletionLock.unlock()
  }

  private func saveGeneration() throws -> Int {
    deletionLock.lock()
    defer { deletionLock.unlock() }
    guard !deletionInProgress else { throw CancellationError() }
    return deletionGeneration
  }

  private func validateSaveGeneration(_ generation: Int) throws {
    deletionLock.lock()
    defer { deletionLock.unlock() }
    guard !deletionInProgress, generation == deletionGeneration else { throw CancellationError() }
  }

  @Published var lastError: PersistenceControllerError?

  static var preview: PersistenceController = {
    let controller = PersistenceController(inMemory: true)
    let viewContext = controller.container.viewContext

    for index in 0..<DataConstants.previewProfileCount {
      let profile = ProfileEntity(context: viewContext)
      profile.id = UUID()
      profile.name = "Sample Profile \(index)"
      profile.dateCreated = Date()
      profile.dateModified = Date()
      profile.epsilon = Double.random(in: ColorConstants.minPositiveValue...80)
      profile.precision = Double.random(in: ColorConstants.minPositiveValue...80)
      profile.threshold = Double.random(in: ColorConstants.minPositiveValue...80)
      profile.somaticBias = Double.random(in: ColorConstants.minPositiveValue...80)
      profile.isFavorite = index == 0
    }

    try? viewContext.save()
    return controller
  }()

  init(inMemory: Bool = false) {
    self.container = NSPersistentContainer(name: "APGIExplorer", managedObjectModel: Self.managedObjectModel)

    if inMemory {
      self.container.persistentStoreDescriptions.first?.url = URL(fileURLWithPath: "/dev/null")
    } else {
      if let appSupportURL = FileManager.default.urls(
        for: .applicationSupportDirectory,
        in: .userDomainMask
      ).first {
        let storeURL = appSupportURL.appendingPathComponent("APGIExplorer.sqlite")
        let description = NSPersistentStoreDescription(url: storeURL)
        description.shouldMigrateStoreAutomatically = true
        description.shouldInferMappingModelAutomatically = true
        #if os(iOS)
          description.setOption(
            FileProtectionType.complete as NSObject,
            forKey: NSPersistentStoreFileProtectionKey
          )
        #endif
        self.container.persistentStoreDescriptions = [description]
      } else {
        self.lastError = .directoryAccessFailed
        guard
          let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
            .first
        else {
          self.lastError = .directoryAccessFailed
          return
        }
        let storeURL = documentsURL.appendingPathComponent("APGIExplorer.sqlite")
        let description = NSPersistentStoreDescription(url: storeURL)
        description.shouldMigrateStoreAutomatically = true
        description.shouldInferMappingModelAutomatically = true
        #if os(iOS)
          description.setOption(
            FileProtectionType.complete as NSObject,
            forKey: NSPersistentStoreFileProtectionKey
          )
        #endif
        self.container.persistentStoreDescriptions = [description]
      }
    }

    self.container.loadPersistentStores { _, error in
      if let error {
        self.lastError = .storeLoadFailed(error)
      }
    }

    self.container.viewContext.automaticallyMergesChangesFromParent = true
    self.container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy

    self.container.viewContext.name = "viewContext"
    self.container.viewContext.transactionAuthor = "app"
  }

  // MARK: - Save Operations

  func saveProfile(_ profile: QuizProfile) async throws {
    let generation = try saveGeneration()
    let context = self.container.viewContext

    try await Task.detached(priority: .userInitiated) {
      try await context.perform {
        try self.validateSaveGeneration(generation)
        let fetchRequest: NSFetchRequest<ProfileEntity> = ProfileEntity.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "id == %@", profile.id as CVarArg)

        let entity: ProfileEntity =
          if let existing = try context.fetch(fetchRequest).first {
            existing
          } else {
            ProfileEntity(context: context)
          }

        try entity.update(from: profile)

        if context.hasChanges {
          try context.save()
        }
      }
    }.value
  }

  func saveProfileSync(_ profile: QuizProfile) throws {
    let generation = try saveGeneration()
    try validateSaveGeneration(generation)
    let context = self.container.viewContext

    let fetchRequest: NSFetchRequest<ProfileEntity> = ProfileEntity.fetchRequest()
    fetchRequest.predicate = NSPredicate(format: "id == %@", profile.id as CVarArg)

    let entity: ProfileEntity =
      if let existing = try context.fetch(fetchRequest).first {
        existing
      } else {
        ProfileEntity(context: context)
      }

    try entity.update(from: profile)

    if context.hasChanges {
      try context.save()
    }
  }

  // MARK: - Fetch Operations

  func fetchProfiles(
    sortBy: ProfileSortOption = .dateModified,
    ascending: Bool = false
  ) async throws -> [QuizProfile] {
    let context = self.container.newBackgroundContext()
    context.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy

    return try await Task.detached(priority: .userInitiated) {
      try await context.perform {
        let fetchRequest: NSFetchRequest<ProfileEntity> = ProfileEntity.fetchRequest()
        fetchRequest.sortDescriptors = [
          NSSortDescriptor(key: sortBy.rawValue, ascending: ascending)
        ]

        let entities = try context.fetch(fetchRequest)
        return try entities.map { try $0.toQuizProfile() }
      }
    }.value
  }

  func fetchProfile(id: UUID) async throws -> QuizProfile? {
    let context = self.container.viewContext

    return try await Task.detached(priority: .userInitiated) {
      try await context.perform {
        let fetchRequest: NSFetchRequest<ProfileEntity> = ProfileEntity.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "id == %@", id as CVarArg)
        fetchRequest.fetchLimit = DataConstants.fetchLimit

        guard let entity = try context.fetch(fetchRequest).first else {
          return nil
        }

        return try entity.toQuizProfile()
      }
    }.value
  }

  func searchProfiles(query: String) async throws -> [QuizProfile] {
    let context = self.container.viewContext

    return try await Task.detached(priority: .userInitiated) {
      try await context.perform {
        let fetchRequest: NSFetchRequest<ProfileEntity> = ProfileEntity.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "name CONTAINS[cd] %@", query)
        fetchRequest.sortDescriptors = [NSSortDescriptor(key: "dateModified", ascending: false)]

        let entities = try context.fetch(fetchRequest)
        return try entities.map { try $0.toQuizProfile() }
      }
    }.value
  }

  // MARK: - Delete Operations

  func deleteProfile(_ profile: QuizProfile) async throws {
    let context = self.container.viewContext

    try await Task.detached(priority: .userInitiated) {
      try await context.perform {
        let fetchRequest: NSFetchRequest<ProfileEntity> = ProfileEntity.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "id == %@", profile.id as CVarArg)

        if let entity = try context.fetch(fetchRequest).first {
          context.delete(entity)
          try context.save()
        }
      }
    }.value
  }

  func deleteAllProfiles() async throws {
    let context = self.container.viewContext

    try await Task.detached(priority: .userInitiated) {
      try await context.perform {
        let fetchRequest: NSFetchRequest<NSFetchRequestResult> = ProfileEntity.fetchRequest()
        let deleteRequest = NSBatchDeleteRequest(fetchRequest: fetchRequest)

        try context.execute(deleteRequest)
        try context.save()
      }
    }.value
  }

  /// Delete personal profiles and questionnaire journals in one Core Data save.
  func deletePersonalData() async throws {
    let context = container.viewContext
    try await context.perform {
      do {
        let profiles: NSFetchRequest<ProfileEntity> = ProfileEntity.fetchRequest()
        let sessions: NSFetchRequest<QuizSession> = QuizSession.fetchRequest()
        for profile in try context.fetch(profiles) { context.delete(profile) }
        for session in try context.fetch(sessions) { context.delete(session) }
        if context.hasChanges { try context.save() }
      } catch {
        context.rollback()
        throw error
      }
    }
  }

  // MARK: - Favorite Management

  func toggleFavorite(_ profile: QuizProfile) async throws {
    let context = self.container.viewContext

    try await Task.detached(priority: .userInitiated) {
      try await context.perform {
        let fetchRequest: NSFetchRequest<ProfileEntity> = ProfileEntity.fetchRequest()
        fetchRequest.predicate = NSPredicate(format: "id == %@", profile.id as CVarArg)

        if let entity = try context.fetch(fetchRequest).first {
          entity.isFavorite.toggle()
          try context.save()
        }
      }
    }.value
  }
}

enum ProfileSortOption: String, CaseIterable {
  case name
  case dateCreated
  case dateModified
  case epsilon
  case precision
}

extension PersistenceController {
  /// Preserve each personal session's item history locally, including completed sessions.
  /// This journal is never enqueued for research upload.
  func savePersonalSession(_ snapshot: QuizModel.Snapshot) throws {
    let generation = try saveGeneration()
    let data = try JSONEncoder().encode(snapshot)
    let context = container.viewContext
    try context.performAndWait {
      try validateSaveGeneration(generation)
      let request = QuizSession.fetchRequest()
      request.predicate = NSPredicate(format: "id == %@", snapshot.sessionID as CVarArg)
      let session = try context.fetch(request).first ?? QuizSession(context: context)
      if session.isInserted {
        session.id = snapshot.sessionID
        session.createdAt = Date()
      }
      session.jsonData = data
      session.progress = Int32(snapshot.answers.count * 100 / 35)
      session.isCompleted = Set(snapshot.answers.keys) == APGIScorer.requiredItemIDs
        && snapshot.answers.values.allSatisfy { (1...4).contains($0) }
      if session.isCompleted && session.completedAt == nil { session.completedAt = Date() }
      try context.save()
    }
  }
}
