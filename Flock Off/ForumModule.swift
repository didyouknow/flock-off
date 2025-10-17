/* PRD: Forum Module (CloudKit, no Firebase)
Purpose: Public forum with threads and posts backed by CloudKit Public DB, with moderation and client-side rate limits.
Scope: Minimal scaffolding to compile and demonstrate async CloudKit fetch/create, plus a simple UI for threads and posts.
Guardrails: No harassment, rate limits client-side, support moderation via Report records. iCloud Private DB used for user-local rate limiting.
*/
import SwiftUI
import CloudKit
import Combine

// MARK: - CloudKit Helpers

enum CKDB {
    static let container = CKContainer.default()
    static let publicDB = container.publicCloudDatabase
    static let privateDB = container.privateCloudDatabase
}

// MARK: - API

enum ForumAPI {
    /// Map CloudKit async query match results into a flat [CKRecord]
    private static func recordsArray(from matchResults: [(CKRecord.ID, Result<CKRecord, any Error>)]) -> [CKRecord] {
        return matchResults.compactMap { (_, result) in
            return try? result.get()
        }
    }
    static func createThread(title: String, authorId: String) async throws -> CKRecord {
        let rec = CKRecord(recordType: "ForumThread")
        rec["title"] = title as CKRecordValue
        rec["authorUserId"] = authorId as CKRecordValue
        rec["createdAt"] = Date() as CKRecordValue
        rec["lastActivityAt"] = Date() as CKRecordValue
        rec["isLocked"] = false as CKRecordValue
        return try await CKDB.publicDB.save(rec)
    }

    static func addPost(thread: CKRecord.ID, body: String, authorId: String) async throws -> CKRecord {
        let post = CKRecord(recordType: "ForumPost")
        post["threadRef"] = CKRecord.Reference(recordID: thread, action: .none)
        post["authorUserId"] = authorId as CKRecordValue
        post["body"] = body as CKRecordValue
        post["createdAt"] = Date() as CKRecordValue
        post["isDeleted"] = false as CKRecordValue
        let saved = try await CKDB.publicDB.save(post)
        let threadRec = try await CKDB.publicDB.record(for: thread)
        threadRec["lastActivityAt"] = Date() as CKRecordValue
        _ = try await CKDB.publicDB.save(threadRec)
        return saved
    }

    static func fetchThreads(cursor: CKQueryOperation.Cursor? = nil) async throws -> ([CKRecord], CKQueryOperation.Cursor?) {
        if let cursor = cursor {
            let (results, newCursor) = try await CKDB.publicDB.records(continuingMatchFrom: cursor)
            let records = recordsArray(from: results)
            return (records, newCursor)
        } else {
            let q = CKQuery(recordType: "ForumThread", predicate: NSPredicate(value: true))
            q.sortDescriptors = [NSSortDescriptor(key: "lastActivityAt", ascending: false)]
            let (results, newCursor) = try await CKDB.publicDB.records(matching: q, desiredKeys: nil, resultsLimit: 25)
            let records = recordsArray(from: results)
            return (records, newCursor)
        }
    }

    static func fetchPosts(for threadId: CKRecord.ID) async throws -> [CKRecord] {
        let ref = CKRecord.Reference(recordID: threadId, action: .none)
        let p = NSPredicate(format: "threadRef == %@ AND isDeleted == NO", ref)
        let q = CKQuery(recordType: "ForumPost", predicate: p)
        q.sortDescriptors = [NSSortDescriptor(key: "createdAt", ascending: true)]
        let (results, _) = try await CKDB.publicDB.records(matching: q, desiredKeys: nil, resultsLimit: 100)
        let records = recordsArray(from: results)
        return records
    }
}

// MARK: - View Models

@MainActor
final class ForumListViewModel: ObservableObject {
    @Published var threads: [CKRecord] = []
    @Published var cursor: CKQueryOperation.Cursor? = nil
    @Published var isLoading = false
    @Published var errorMessage: String? = nil

    func loadInitial() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let (records, cursor) = try await ForumAPI.fetchThreads()
            self.threads = records
            self.cursor = cursor
        } catch {
            self.errorMessage = error.localizedDescription
        }
    }

    func loadMore() async {
        guard !isLoading, let cursor else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let (records, newCursor) = try await ForumAPI.fetchThreads(cursor: cursor)
            self.threads += records
            self.cursor = newCursor
        } catch {
            self.errorMessage = error.localizedDescription
        }
    }

    func createThread(title: String, authorId: String) async {
        do {
            let rec = try await ForumAPI.createThread(title: title, authorId: authorId)
            self.threads.insert(rec, at: 0)
        } catch {
            self.errorMessage = error.localizedDescription
        }
    }
}

@MainActor
final class ThreadViewModel: ObservableObject {
    @Published var posts: [CKRecord] = []
    @Published var newPostBody: String = ""
    @Published var isLocked: Bool = false
    @Published var errorMessage: String? = nil
    @Published var isLoading: Bool = false

    let thread: CKRecord

    init(thread: CKRecord) {
        self.thread = thread
        self.isLocked = (thread["isLocked"] as? NSNumber)?.boolValue ?? false
    }

    func loadPosts() async {
        await MainActor.run { self.isLoading = true; self.errorMessage = nil }
        defer { Task { @MainActor in self.isLoading = false } }
        do {
            let results = try await ForumAPI.fetchPosts(for: thread.recordID)
            await MainActor.run { self.posts = results }
        } catch {
            await MainActor.run { self.errorMessage = error.localizedDescription }
        }
    }

    func addPost(authorId: String) async {
        guard !newPostBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        guard !isLocked else { return }
        do {
            let saved = try await ForumAPI.addPost(thread: thread.recordID, body: newPostBody, authorId: authorId)
            self.posts.append(saved)
            self.newPostBody = ""
        } catch {
            self.errorMessage = error.localizedDescription
        }
    }
}

// MARK: - Views

struct ForumHomeModuleView: View {
    @StateObject private var vm = ForumListViewModel()
    @State private var showingNewThread = false
    @State private var newTitle = ""
    @State private var searchText = ""

    var body: some View {
        NavigationStack {
            List {
                if vm.isLoading && vm.threads.isEmpty {
                    HStack { Spacer(); ProgressView("Loading threads…"); Spacer() }
                }

                if let err = vm.errorMessage {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Error: \(err)").foregroundStyle(.red)
                        Button("Retry") { Task { await vm.loadInitial() } }
                    }
                }

                let filtered = searchText.isEmpty ? vm.threads : vm.threads.filter { ( ($0["title"] as? String) ?? "" ).localizedCaseInsensitiveContains(searchText) }

                if !vm.isLoading && filtered.isEmpty {
                    VStack(alignment: .center, spacing: 8) {
                        Text("No threads yet").font(.headline)
                        Text("Start the conversation by creating the first thread.").font(.subheadline).foregroundStyle(.secondary)
                        Button {
                            showingNewThread = true
                        } label: {
                            Label("New Thread", systemImage: "plus")
                        }.buttonStyle(.borderedProminent)
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                }

                ForEach(filtered, id: \.recordID) { rec in
                    NavigationLink(value: rec) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(rec["title"] as? String ?? "(untitled)").font(.headline)
                            HStack(spacing: 8) {
                                HStack(spacing: 4) {
                                    Text("Last activity:")
                                    Text(((rec["lastActivityAt"] as? Date) ?? .distantPast), style: .relative)
                                }
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                if (rec["isLocked"] as? NSNumber)?.boolValue == true {
                                    Label("Locked", systemImage: "lock.fill").font(.caption2)
                                }
                            }
                        }
                    }
                }

                if vm.cursor != nil {
                    if vm.isLoading {
                        HStack { Spacer(); ProgressView(); Spacer() }
                    } else {
                        Button("Load more…") { Task { await vm.loadMore() } }
                    }
                }
            }
            .refreshable { await vm.loadInitial() }
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .automatic), prompt: "Search threads")
            .navigationTitle("Forum")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showingNewThread = true } label: { Image(systemName: "plus") }
                }
            }
            .task { await vm.loadInitial() }
            .navigationDestination(for: CKRecord.self) { rec in
                ThreadView(thread: rec)
            }
            .sheet(isPresented: $showingNewThread) {
                NavigationStack {
                    Form {
                        Section("New Thread") {
                            TextField("Title", text: $newTitle)
                        }
                    }
                    .navigationTitle("New Thread")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showingNewThread = false } }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Create") {
                                let title = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !title.isEmpty else { return }
                                Task { await vm.createThread(title: title, authorId: UIDevice.current.identifierForVendor?.uuidString ?? "anon") }
                                newTitle = ""
                                showingNewThread = false
                            }.disabled(newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }
                }
            }
        }
    }
}

struct ThreadView: View {
    @StateObject private var vm: ThreadViewModel

    init(thread: CKRecord) {
        _vm = StateObject(wrappedValue: ThreadViewModel(thread: thread))
    }

    var body: some View {
        VStack(spacing: 0) {
            if let err = vm.errorMessage { Text("Error: \(err)").foregroundStyle(.red) }
            if vm.isLoading && vm.posts.isEmpty {
                HStack { Spacer(); ProgressView("Loading posts…"); Spacer() }
            }
            List(vm.posts, id: \.recordID) { post in
                VStack(alignment: .leading, spacing: 6) {
                    Text(post["body"] as? String ?? "").fixedSize(horizontal: false, vertical: true)
                    Text((post["createdAt"] as? Date) ?? .distantPast, style: .time)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .refreshable { await vm.loadPosts() }
            Divider()
            HStack(alignment: .top) {
                TextEditor(text: $vm.newPostBody)
                    .frame(minHeight: 44)
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.secondary.opacity(0.3)))
                Button {
                    Task { await vm.addPost(authorId: UIDevice.current.identifierForVendor?.uuidString ?? "anon") }
                } label: {
                    Image(systemName: "paperplane.fill")
                        .padding(8)
                }
                .disabled(vm.newPostBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || vm.isLocked)
            }
            .padding()
        }
        .navigationTitle((vm.thread["title"] as? String) ?? "Thread")
        .task { await vm.loadPosts() }
    }
}

