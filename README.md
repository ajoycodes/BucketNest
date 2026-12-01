# BucketNest (iOS)

**BucketNest** is a personal bucket list and life goals tracker for iPhone, built for the Mobile Computing course. You sign in with email and password or with Google, add the things you want to do one day, break each one into steps, and mark it as achieved with the date, a short memory note and up to four photos. Everything is stored per user in Cloud Firestore and updates live.

<p>
  <img src="Screenshots/goals.png" width="200" alt="Goals list with search, status and category filters">
  <img src="Screenshots/goal.png" width="200" alt="A goal's page with its checklist steps and progress">
  <img src="Screenshots/ideas.png" width="200" alt="Inspiration ideas by category">
  <img src="Screenshots/dashboard.png" width="200" alt="Progress dashboard">
</p>

SwiftUI, iOS 17+, iPhone, light and dark mode. Firebase iOS SDK 13 (Firebase Authentication and Cloud Firestore) and Google Sign-In for iOS 10 through Swift Package Manager. The Xcode project is generated from `project.yml` with [XcodeGen](https://github.com/yonaskolb/XcodeGen).

## The eight features

| # | Feature | Where it is in the app | Code |
| --- | --- | --- | --- |
| 1 | **User authentication** (Firebase Authentication, email and password) | First screen: **Log In / Register** switch. Errors show under the field they're about (wrong password, email already in use, weak password, passwords don't match). You stay signed in after closing the app. **Log Out** is in the account sheet behind your initial, top right of every tab. | `Auth/AuthStore.swift`, `Auth/AuthView.swift`, `Auth/AccountSheet.swift` |
| 2 | **Bucket list goals** (add, view, edit, delete in Cloud Firestore, live) | **Goals** tab. **New Goal** button at the bottom; tap a card to open it; **•••** on the goal page (or a long press on the card) to **Edit** or **Delete**. Delete asks first. Each goal has a title, description, category (Travel, Adventure, Learning, Food, Personal), priority (Low, Medium, High) and an optional target date. | `Goals/GoalStore.swift`, `Goals/GoalEditorView.swift`, `Goals/GoalsView.swift`, `Goals/GoalDetailView.swift` |
| 3 | **Goal steps** (checklist with progress) | Goal page, **Steps** card: type in **Add a step**, tap a step to tick it, **•••** on a step to **Rename**, **Move Up / Down** or **Delete Step**. The bar and "3 of 5 steps" update as you tick; the goal's card in the list shows the same count and bar. | `Goals/GoalDetailView.swift`, `GoalStore` step methods, `Goals/GoalRow.swift` |
| 4 | **Achieve goals** | **Mark as Achieved** on the goal page opens a sheet with the completion date (today unless you change it) and a memory note. Achieved goals move to the **Achieved** section of the Goals list and the **Achieved** tab, with the date and the note. **Move Back to Pending** on the goal page (or a long press in the Achieved tab) undoes it. | `Goals/AchieveSheet.swift`, `Achieved/AchievedView.swift` |
| 5 | **Inspiration ideas** (JSON parsing) | **Ideas** tab: 40 ideas across the five categories, filtered by category. The round **+** adds an idea to your list in one tap; it then shows a tick and "On your list". The ideas come from the bundled `Ideas/ideas.json`, decoded with `Codable` (see below). | `Ideas/ideas.json`, `Ideas/Idea.swift`, `Ideas/IdeasView.swift` |
| 6 | **Filter and search** | Top of the **Goals** tab: search by title, **All / Pending / Achieved**, and the five categories on one track, each with how many goals it would show. Tap a category to show only it, and tap it again to show them all. They all apply together. When nothing matches, a card says why ("No achieved goals in Food match “paris”.") and offers **Clear Filters**. | `Goals/GoalFilter.swift`, `Goals/GoalsView.swift` |
| 7 | **Surprise me** | **Surprise me** button at the bottom of the Goals tab: one random pending goal as a card (with its progress and next step), **Open Goal** and **Another one**. When nothing is pending it says so kindly and offers Ideas or a new goal. | `Goals/SurpriseSheet.swift` |
| 8 | **Progress dashboard** | **Dashboard** tab: total goals (and how many are pending), achieved goals with the percentage, a count per category, and the next five pending goals by target date, with overdue ones flagged in red. | `Dashboard/DashboardView.swift` |

### Added after the brief

| Feature | Where it is in the app | Code |
| --- | --- | --- |
| **Continue with Google** | Under **Log In** on the first screen. Google's account chooser opens, then Firebase signs you in with that Google account; the same button works for a new or a returning user. The button only shows when the Firebase config has a Google client and the app has its URL scheme (see Firebase setup). | `Auth/AuthStore.swift` (`signInWithGoogle`), `Auth/AuthView.swift` |
| **Account sheet** | Tap your initial, top right of every tab: your email, whether you signed in with email or Google, your goals / achieved / steps done, when you joined, and **Log Out** (asks first). | `Auth/AccountSheet.swift` |
| **Forgot password** | **Forgot password?** under the password field on the Log In side. It emails a reset link to the address typed above. The message is the same whether or not the address has an account, so the screen can't be used to find out who uses BucketNest. | `Auth/AuthView.swift` (`sendReset`), `AuthStore.sendPasswordReset` |
| **Delete account** | **Delete Account** at the bottom of the account sheet. It says how many goals will go, then asks for your password (or opens Google's chooser for a Google account), because Firebase only deletes an account after a fresh sign-in. It deletes every goal with its photos first and the account last, so a failure never leaves an account with half its goals gone. App Store rules require this for any app with sign-up. | `Auth/AccountSheet.swift` (`DeleteAccountSheet`), `AuthStore.deleteAccount`, `AccountData.deleteAll` |
| **Photos on achieved goals** | Up to four photos per goal, from the photo library. Add them in the **Mark as achieved** sheet or in the **Photos** card on an achieved goal's page; tap one to see it full screen, swipe between them, and delete with the bin. The first photo is the cover of the goal's card in the **Achieved** tab. Photos stay with the goal if it's moved back to pending, and are deleted with it. | `Photos/GoalPhotos.swift`, `Photos/PhotoViews.swift`, `Goals/AchieveSheet.swift`, `Achieved/AchievedView.swift` |

<p>
  <img src="Screenshots/log-in.png" width="200" alt="Log in screen with Continue with Google">
  <img src="Screenshots/account.png" width="200" alt="Account sheet">
  <img src="Screenshots/goal-photos.png" width="200" alt="Photos card on an achieved goal">
  <img src="Screenshots/photo-viewer.png" width="200" alt="A photo full screen">
</p>

### JSON parsing

`BucketNest/Ideas/ideas.json` ships inside the app. It looks like this:

```json
{
  "version": 1,
  "ideas": [
    { "id": "travel-northern-lights", "category": "travel",
      "title": "See the northern lights",
      "description": "Stand under a clear winter sky far up north and watch green light ripple overhead." }
  ]
}
```

`IdeaLibrary.load()` in `Ideas/Idea.swift` reads the file from the app bundle and decodes it with `JSONDecoder` into `[Idea]`. `Idea` is a `Codable` struct, and its `category` is the same `GoalCategory` enum the goals use, decoded from its raw value, so a typo in the file fails loudly instead of turning into the wrong category. The ideas are written for this app.

## More screenshots

<p>
  <img src="Screenshots/new-goal.png" width="200" alt="New goal sheet">
  <img src="Screenshots/achieve.png" width="200" alt="Mark as achieved sheet">
  <img src="Screenshots/surprise.png" width="200" alt="Surprise me">
  <img src="Screenshots/achieved.png" width="200" alt="Achieved tab with a photo cover">
</p>

Every screen also has a dark version; see [Design](#design).

## Firebase setup

The app needs a Firebase project with Email/Password (and optionally Google) sign-in and a Cloud Firestore database, plus the project's `GoogleService-Info.plist`. Photos are stored in Firestore too, so Cloud Storage (which needs the paid Blaze plan) isn't used.

This build uses the Firebase project **`bucketnest-ios`** (display name BucketNest, free Spark plan). It has Email/Password and Google sign-in, a Firestore database in `asia-south1` (Mumbai), the rules from [`firestore.rules`](firestore.rules), and the iOS app `com.ajoy.bucketnest`. `.firebaserc` points the Firebase CLI at it, and `firebase.json` lists Email/Password sign-in, so this one command publishes the rules and keeps Email/Password on. Google sign-in was turned on once and stays on; the CLI leaves providers that `firebase.json` doesn't list alone, so its support email doesn't need to live in the repo.

```bash
npx firebase-tools deploy --only firestore,auth
```

To connect a clone to your own project instead:

1. In the [Firebase console](https://console.firebase.google.com), create a project (or open an existing one).
2. **Authentication → Sign-in method → Email/Password → Enable.** For the Google button, also **Add new provider → Google → Enable**, with a support email.
3. **Firestore Database → Create database** (production mode, any location).
4. **Firestore Database → Rules**: paste the contents of [`firestore.rules`](firestore.rules) and **Publish**. Or, with the Firebase CLI: `npx firebase-tools deploy --only firestore,auth --project <your-project-id>` (this also turns on Email/Password, so step 2 is then only needed for Google).
5. **Project settings** (gear icon) **→ General → Your apps → Add app → Apple (iOS)**.
   - **Apple bundle ID:** `com.ajoy.bucketnest` (must match exactly). Nickname: `BucketNest iOS`. Leave App Store ID empty.
   - Click **Register app**, then **Download GoogleService-Info.plist**. (If you turn on Google after this, download it again: only then does it contain `CLIENT_ID` and `REVERSED_CLIENT_ID`.)
6. Move `GoogleService-Info.plist` into the `BucketNest/` folder (next to `App`, `Auth`, `Goals`).
7. Skip the console's "Add Firebase SDK" and "Add initialization code" steps; the project already does both.
8. For Google sign-in, copy `REVERSED_CLIENT_ID` from your plist into `GOOGLE_URL_SCHEME` in `project.yml` and run `xcodegen generate`. Google hands control back to the app through that URL scheme. Without a match, the build prints a warning and the Google button stays hidden (Google Sign-In would crash otherwise).
9. Open the project and run it:
   ```bash
   open BucketNest.xcodeproj
   ```
   Pick an iPhone simulator and press **Run** (⌘R).

`GoogleService-Info.plist` is in `.gitignore` and is not part of the Xcode project. A build step copies it into the app when the file is there. Without it, a fresh clone still builds and shows a **Connect Firebase** screen instead of crashing:

<img src="Screenshots/connect-firebase.png" width="200" alt="Connect Firebase screen">

The Xcode project is generated from `project.yml`. After adding or removing Swift files, run `xcodegen generate` (install with `brew install xcodegen`). To run on a real iPhone, choose your Apple ID team under the target's **Signing & Capabilities**.

## Run it against the local Firebase emulators

No real project needed. The emulators need Node.js and Java 21 or newer.

```bash
npx firebase-tools emulators:start --only auth,firestore --project demo-bucketnest
```

Then in Xcode: **Product → Scheme → Edit Scheme → Run → Arguments** and tick `-useEmulators`. Run the app in the simulator. Auth talks to `127.0.0.1:9099` and Firestore to `127.0.0.1:8080` (SSL off), and the emulator applies the same `firestore.rules`. Accounts, goals and photos live only until the emulators stop; the Emulator UI at http://127.0.0.1:4000 shows them.

The emulator can't reach Google, so in this mode **Continue with Google** signs in as a made-up Google account (`google.tester@example.com`) that the Auth emulator accepts. Google's real account chooser only appears against a real project.

Debug builds also read a few launch arguments that only work with `-useEmulators`, used to check screens in the simulator: `-signIn <email> <password>`, `-seedDemo` (adds sample goals), `-seedPhotos` (adds an achieved goal with the images in the app's `Documents/SeedPhotos` folder, uploaded through the normal photo code), `-tab ideas|achieved|dashboard`, `-openGoal <part of a title>`, `-achieve`, `-surprise`, `-newGoal`, `-category travel|adventure|learning|food|personal`, `-openAccount` and `-googleEmail <email>`. They are compiled out of release builds (`Debug/DebugLaunch.swift`).

## How the data is stored

Each user's goals live under their own uid:

```
users/{uid}/goals/{goalId}
  title:       string     1–100 characters, required
  description: string     up to 1000 characters, may be empty
  category:    string     "travel" | "adventure" | "learning" | "food" | "personal"
  priority:    string     "low" | "medium" | "high"
  targetDate:  timestamp  or null for "someday"
  status:      string     "pending" | "achieved"
  steps:       array      up to 50 of { id: string, title: string, done: bool }
  achievedAt:  timestamp  set when achieved, null while pending
  memoryNote:  string     up to 500 characters, may be empty
  createdAt:   timestamp  set by the server when the goal is added
  updatedAt:   timestamp  set by the server on every change
```

Each photo on a goal is two documents, written together in one batch:

```
users/{uid}/goals/{goalId}/photos/{photoId}
  thumb:      bytes      JPEG, long edge up to 960 px, at most 300 KB (grids and cards)
  width:      int        size of the large copy, in pixels
  height:     int
  createdAt:  timestamp  set by the server; photos are shown in this order

users/{uid}/goals/{goalId}/photoFiles/{photoId}
  data:       bytes      JPEG, long edge up to 2048 px, at most 900 KB (full screen)
```

A Firestore document holds at most 1 MiB, so each picked photo (HEIC, JPEG or PNG, any size) is shrunk on the phone first (`PhotoEncoder`). Grids and the Achieved cards only read the small copies; the large one is downloaded when a photo is opened. Firestore doesn't delete sub-collections with their document, so deleting a goal also deletes its photos (`GoalStore.deletePhotos`), and deleting the account deletes every goal's photos before the goal itself (`AccountData.deleteAll`).

The app reads `users/{currentUser.uid}/goals` with a live snapshot listener (`GoalStore.startListening`), so adds, edits, ticks and deletes show up straight away, including changes made on another device. Steps are stored inside their goal, and every step change writes the whole `steps` array.

## Security rules

[`firestore.rules`](firestore.rules) only lets a signed-in user read or write documents under their own `users/{uid}/goals`. Writes must:

- use only the fields above, with `title`, `description`, `category`, `priority`, `status`, `steps`, `createdAt` and `updatedAt` present;
- have a 1–100 character title, a description of at most 1000 characters and a memory note of at most 500;
- use one of the five categories, three priorities and two statuses;
- have `steps` as a list of at most 50;
- have `targetDate` and `achievedAt` as timestamps or null, and an `achievedAt` timestamp whenever the status is achieved;
- set `updatedAt` to the server time, set `createdAt` to the server time on create, and keep it unchanged on updates.

Photos follow the same owner rule. A small copy must have exactly `thumb`, `width`, `height` and `createdAt`, with `thumb` as bytes of at most 300,000, sizes between 1 and 4096, `createdAt` set to the server time, and its goal must exist. A large copy must have only `data`, as bytes of at most 900,000, and may only be written in the same batch as its small copy (`existsAfter`). Photos can be added and deleted but never edited.

Everything else in the database is closed. Checked against the emulator: the owner can list their goals; another signed-in user and a signed-out request both get `403` when reading or deleting them; and a goal with an unknown category is refused. For photos: a normal photo saves; a small copy over 300 KB, a large copy over 900 KB, a large copy without its small one, a photo on a goal that doesn't exist and an edit to a saved photo are all refused; another user and a signed-out request can't read or delete them. On the live `bucketnest-ios` project, a signed-out read is refused with `403` as well.

## Design

BucketNest uses the same "Pearl" look as the course's Firebase todo app and the Sillage app, and the pieces are copied from them into `BucketNest/Design/`:

- a soft pearl-grey page with a faint warm glow at the top, and near-white sheets;
- near-white cards with large continuous corners, a bright rim and a wide soft shadow on the card shape only;
- row cards with a round category mark on the left, a regular-weight title, a grey subtitle and a quiet grey status on the right, with card corners concentric with the circle;
- one flat, soft colour per category with an SF Symbol in it, never a gradient;
- SF Pro only, regular-weight titles, centred 19pt inline navigation titles;
- grey segmented tracks and a category track with a raised white pill that slides, black ink capsule buttons (white in dark mode), grey text wells with a leading symbol, thin grey progress bars;
- a small squeeze on every press, sliding selections, a hand-off when one view replaces another, a bouncing tick and a spring-filled bar when a step is ticked, and plain fades under Reduce Motion.

The app follows the phone's light or dark setting. In dark mode the page goes near-black, cards turn charcoal with a faint white rim, and the ink buttons flip to white:

<p>
  <img src="Screenshots/goals-dark.png" width="160" alt="Goals list in dark mode">
  <img src="Screenshots/goal-dark.png" width="160" alt="Goal page in dark mode">
  <img src="Screenshots/goal-photos-dark.png" width="160" alt="Photos card in dark mode">
  <img src="Screenshots/achieved-dark.png" width="160" alt="Achieved tab in dark mode">
  <img src="Screenshots/ideas-dark.png" width="160" alt="Ideas tab in dark mode">
</p>
<p>
  <img src="Screenshots/dashboard-dark.png" width="160" alt="Dashboard in dark mode">
  <img src="Screenshots/log-in-dark.png" width="160" alt="Log in screen in dark mode">
  <img src="Screenshots/new-goal-dark.png" width="160" alt="New goal sheet in dark mode">
  <img src="Screenshots/surprise-dark.png" width="160" alt="Surprise me in dark mode">
  <img src="Screenshots/account-dark.png" width="160" alt="Account sheet in dark mode">
</p>

## Project layout

```
BucketNest/
  App/
    BucketNestApp.swift     App entry point, navigation title style
    FirebaseSetup.swift     Starts Firebase: real project, local emulators, or not configured
    RootView.swift          Log-in screen or the app; Connect Firebase screen
    MainTabView.swift       Goals, Ideas, Achieved and Dashboard tabs; account button
  Auth/
    AuthStore.swift         Signed-in user, email and Google sign-in, log out, error messages
    AuthView.swift          Log in and register screen, Continue with Google
    AccountSheet.swift      Account button and sheet
  Goals/
    Goal.swift              Goal, step, category, priority and status models; date labels
    GoalStore.swift         Firestore: live read, add, edit, steps, achieve, reopen, delete
    GoalFilter.swift        Category, status and title search filters
    GoalsView.swift         Goals tab: search, filters, sections, Surprise me and New Goal
    GoalRow.swift           A goal's card in the list
    GoalDetailView.swift    A goal's page with its steps
    GoalEditorView.swift    New and edit goal sheet
    AchieveSheet.swift      Mark as achieved sheet
    SurpriseSheet.swift     Surprise me sheet
  Ideas/
    ideas.json              40 bundled ideas
    Idea.swift              Codable model and JSON loading
    IdeasView.swift         Ideas tab
  Photos/
    GoalPhotos.swift        Shrinking, saving, loading and deleting a goal's photos
    PhotoViews.swift        Photos card, full-screen viewer, photo row in the achieve sheet
  Achieved/
    AchievedView.swift      Achieved tab
  Dashboard/
    DashboardView.swift     Progress dashboard
  Design/
    Colors.swift            Light and dark colour tokens
    Theme.swift             Cards, wells, buttons, press effect, motion
    Pearl.swift             Page, category mark, segmented control, category filter, progress bar, tick
    Typography.swift        SF Pro helpers
  Debug/
    DebugLaunch.swift       Debug-only launch arguments and sample data (emulators only)
  Info.plist                Google sign-in URL scheme (the rest is generated)
  Assets.xcassets           App icon, the log-in mark, Google's G
Screenshots/                Screenshots used in this README
project.yml                 XcodeGen project definition
firestore.rules             Firestore security rules
firebase.json               Rules path, Email/Password sign-in and emulator ports for the Firebase CLI
.firebaserc                 The Firebase project the CLI deploys to
```
