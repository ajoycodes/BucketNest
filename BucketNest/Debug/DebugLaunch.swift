#if DEBUG
import Foundation
import FirebaseAuth
import FirebaseFirestore

/// Launch arguments for checking screens in the simulator. Debug builds only, and the
/// seed only runs against the emulators.
///
/// - `-signIn <email> <password>` logs in to an emulator account
/// - `-seedDemo`       fills an empty account with sample goals (emulators only)
/// - `-tab <name>`     opens on goals, ideas, achieved or dashboard
/// - `-openGoal <text>` opens the first goal whose title contains the text
/// - `-surprise`       opens Surprise me
/// - `-newGoal`        opens the goal editor
/// - `-category <name>` filters the Goals tab to one category
/// - `-achieve`        with `-openGoal`, opens the Mark as achieved sheet
/// - `-openAccount`    opens the account sheet
/// - `-seedPhotos`     adds an achieved goal with the photos in the app's
///                     Documents/SeedPhotos folder (emulators only)
/// - `-googleEmail <email>` the made-up Google account the emulator signs in
@MainActor
enum DebugLaunch {
    private static let args = ProcessInfo.processInfo.arguments
    private static var used: Set<String> = []

    static func has(_ flag: String) -> Bool { args.contains(flag) }

    static func value(after flag: String) -> String? {
        guard let i = args.firstIndex(of: flag), args.indices.contains(i + 1) else { return nil }
        return args[i + 1]
    }

    /// True the first time it's asked about a flag that was passed.
    static func takeFlag(_ flag: String) -> Bool {
        guard args.contains(flag), !used.contains(flag) else { return false }
        used.insert(flag)
        return true
    }

    static func goalToOpen(in goals: [Goal]) -> Goal? {
        guard let text = value(after: "-openGoal"), !used.contains("-openGoal"),
              let goal = goals.first(where: { $0.title.localizedStandardContains(text) }) else { return nil }
        used.insert("-openGoal")
        return goal
    }

    /// A made-up Google identity the Auth emulator accepts in place of a real Google
    /// sign-in. `-googleEmail <email>` picks the address (default google.tester@example.com).
    static func emulatorGoogleCredential() -> AuthCredential {
        let email = value(after: "-googleEmail") ?? "google.tester@example.com"
        let claims: [String: Any] = ["sub": "emulator-" + email, "email": email, "email_verified": true]
        let token = String(data: (try? JSONSerialization.data(withJSONObject: claims)) ?? Data(), encoding: .utf8) ?? "{}"
        return GoogleAuthProvider.credential(withIDToken: token, accessToken: "")
    }

    /// `-signIn <email> <password>` logs in to an emulator account on launch.
    static func signInIfAsked(_ auth: AuthStore) async {
        guard FirebaseSetup.usesEmulators, let i = args.firstIndex(of: "-signIn"), args.indices.contains(i + 2) else { return }
        while auth.isChecking { try? await Task.sleep(for: .milliseconds(50)) }
        guard auth.user == nil else { return }
        try? await auth.logIn(email: args[i + 1], password: args[i + 2])
    }

    static func apply(app: AppState, store: GoalStore) {
        switch value(after: "-tab") {
        case "ideas": app.tab = .ideas
        case "achieved": app.tab = .achieved
        case "dashboard": app.tab = .dashboard
        default: break
        }
        if args.contains("-seedDemo") && FirebaseSetup.usesEmulators {
            Task {
                // Wait for the first snapshot, then seed once per account.
                while store.isLoading { try? await Task.sleep(for: .milliseconds(100)) }
                if !store.goals.contains(where: { $0.title == "See the northern lights" }) {
                    DemoSeed.write(uid: store.uid)
                }
            }
        }
        if args.contains("-seedPhotos") && FirebaseSetup.usesEmulators {
            Task { await DemoSeed.photos(store: store) }
        }
    }
}

/// Sample goals for screenshots, written straight to the emulator.
enum DemoSeed {
    static let photoGoal = "Chase waterfalls in Iceland"

    /// An achieved goal with photos, uploaded through the app's own photo code from
    /// Documents/SeedPhotos (copied in with `simctl get_app_container`).
    @MainActor
    static func photos(store: GoalStore) async {
        while store.isLoading { try? await Task.sleep(for: .milliseconds(100)) }
        if !store.goals.contains(where: { $0.title == photoGoal }) {
            let day: TimeInterval = 86_400
            try? await store.collection.document().setData([
                "title": photoGoal, "category": "travel", "priority": "high",
                "description": "Drive the ring road in a camper van and stand as close to the falls as the spray allows.",
                "targetDate": NSNull(), "status": "achieved",
                "achievedAt": Timestamp(date: .now - 5 * day),
                "memoryNote": "Walked behind a waterfall and came back soaked. Worth every drop.",
                "steps": [("Rent a camper van", true), ("Plan the ring road", true), ("Pack a proper rain jacket", true)]
                    .map { ["id": UUID().uuidString, "title": $0.0, "done": $0.1] },
                "createdAt": FieldValue.serverTimestamp(), "updatedAt": FieldValue.serverTimestamp(),
            ])
        }
        var goal: Goal?
        for _ in 0..<50 where goal == nil {
            goal = store.goals.first { $0.title == photoGoal }
            if goal == nil { try? await Task.sleep(for: .milliseconds(100)) }
        }
        guard let goal, (try? await store.photoMeta(of: goal.id).getDocuments())?.isEmpty ?? false else { return }
        let folder = URL.documentsDirectory.appending(path: "SeedPhotos")
        let files = ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        let originals = files.compactMap { try? Data(contentsOf: $0) }
        await store.addPhotos(Array(originals.prefix(PhotoLimits.perGoal)), to: goal.id)
    }

    static func write(uid: String) {
        let goals = Firestore.firestore().collection("users").document(uid).collection("goals")
        let day: TimeInterval = 86_400
        let now = Date.now

        func steps(_ items: [(String, Bool)]) -> [[String: Any]] {
            items.map { ["id": UUID().uuidString, "title": $0.0, "done": $0.1] }
        }

        let samples: [[String: Any]] = [
            [
                "title": "See the northern lights", "category": "travel", "priority": "high",
                "description": "A week in Tromsø in February, far from the city lights, with a guide who chases clear skies.",
                "targetDate": Timestamp(date: now + 68 * day),
                "steps": steps([("Pick a week in February", true), ("Book flights to Tromsø", true),
                                ("Find a guide with a van", false), ("Buy proper winter boots", false),
                                ("Practise night photos", false)]),
            ],
            [
                "title": "Learn to surf", "category": "adventure", "priority": "medium",
                "description": "Stand up on a green wave and ride it all the way in.",
                "targetDate": Timestamp(date: now + 12 * day),
                "steps": steps([("Book five lessons", true), ("Buy a wetsuit", true), ("Pop up on the sand", true),
                                ("Catch a white-water wave", false), ("Ride a green wave", false)]),
            ],
            [
                "title": "Bake real sourdough", "category": "food", "priority": "low",
                "description": "A loaf with an open crumb and a crackling crust.",
                "targetDate": Timestamp(date: now - 3 * day),
                "steps": steps([("Make a starter", true), ("Feed it for a week", false), ("Bake the first loaf", false)]),
            ],
            [
                "title": "Speak Spanish with ease", "category": "learning", "priority": "high",
                "description": "Hold a relaxed half-hour conversation in Madrid.",
                "targetDate": Timestamp(date: now + 200 * day),
                "steps": steps([("Finish the beginner course", true), ("Find a conversation partner", false),
                                ("Watch a film without subtitles", false), ("Book a week in Madrid", false)]),
            ],
            [
                "title": "Ride a night train", "category": "travel", "priority": "medium",
                "description": "Vienna to Venice in a sleeper cabin.",
                "targetDate": Timestamp(date: now + 30 * day),
                "steps": [[String: Any]](),
            ],
            [
                "title": "Write to my future self", "category": "personal", "priority": "medium",
                "description": "Seal it and open it in ten years.",
                "targetDate": NSNull(),
                "steps": [[String: Any]](),
            ],
        ]

        let achieved: [[String: Any]] = [
            [
                "title": "Run a half marathon", "category": "personal", "priority": "high",
                "description": "21 kilometres, any pace.",
                "achievedAt": Timestamp(date: now - 40 * day),
                "memoryNote": "It rained the whole way and I still grinned at the finish. 2:04.",
                "steps": steps([("Run 5 km", true), ("Run 10 km", true), ("Run 18 km", true)]),
            ],
            [
                "title": "Take a pottery class", "category": "learning", "priority": "medium",
                "description": "Throw a bowl on the wheel.",
                "achievedAt": Timestamp(date: now - 12 * day),
                "memoryNote": "My bowl is lopsided and I use it every single morning.",
                "steps": [[String: Any]](),
            ],
        ]

        for var goal in samples {
            goal["status"] = "pending"
            goal["achievedAt"] = NSNull()
            goal["memoryNote"] = ""
            goal["createdAt"] = FieldValue.serverTimestamp()
            goal["updatedAt"] = FieldValue.serverTimestamp()
            goals.document().setData(goal)
        }
        for var goal in achieved {
            goal["status"] = "achieved"
            goal["targetDate"] = NSNull()
            goal["createdAt"] = FieldValue.serverTimestamp()
            goal["updatedAt"] = FieldValue.serverTimestamp()
            goals.document().setData(goal)
        }
    }
}
#endif
