# Gather

Gather is a Flutter mobile application that helps users plan group gatherings in an organized and collaborative way.

## Project purpose

Planning a group gathering can be difficult because people may have different schedules, locations, preferences, and budgets. Gather provides a shared application where users can create gatherings, invite others, share their preferences, and participate in group decisions.

## Final Features and Status

The **Essential/Optional** labels below are a proposed classification; confirm them against the team's approved scope. “Implemented” describes functionality represented in the current project work, not a claim that every end-to-end test has passed.

| Feature | Scope | Current status |
|---|---|---|
| Email/password sign-up, login, password reset | Essential | Implemented |
| Create gatherings (title, date range, budget, activities) | Essential | Implemented |
| Invite registered users by email or friends list | Essential | Implemented |
| Accept/decline invitations and manage participants | Essential | Implemented |
| Collect date/time and location preferences | Essential | Implemented; verify complete flow |
| Date voting and organizer finalization | Essential | Implemented; regression testing needed |
| Place recommendations, voting, and finalization | Essential | Implemented; regression testing needed |
| Home page, gathering details, final plan | Essential | Implemented |
| Add/remove friends | Optional | Implemented |
| Profile settings | Optional | Implemented |
| In-app invitation and voting notifications | Optional | Implemented/in integration; verify each event |
| Push notifications when app is closed | Optional | Not supported |
| Invite by shareable link | Optional | Not supported in current flow |

## Setup/Run Steps
1. Clone the repository:
git clone https://github.com/KawtharAlomran/gather.git

2. Install the dependencies:
flutter pub get

3. Run the application:
flutter run

4. Use the following test account:
- Email: nour@example.com
- Password: gather123


### Firebase configuration:   
    The application is connected to Firebase Authentication and Cloud Firestore through the generated `firebase_options.dart` configuration. No Firebase service-account keys or private credentials are included in the repository. A dedicated test account is provided above for demonstration purposes.


## Packages and Purpose

Packages listed below are declared in `pubspec.yaml`. A declared dependency is not necessarily used in every build or feature.

| Package | Purpose |
|---|---|
| `flutter` | Application UI and framework |
| `firebase_core` | Firebase initialization |
| `firebase_auth` | Authentication and account management |
| `cloud_firestore` | Persistent application data and live listeners |
| `firebase_storage` | Firebase file storage integration (confirm active use) |
| `cloud_functions` | Cloud Functions client integration (confirm active use; not required for current in-app notifications) |
| `table_calendar` | Date/calendar interface |
| `flutter_map` | Interactive maps |
| `latlong2` | Geographic coordinates and distance utilities |
| `geocoding` | Address-to-coordinate conversion and reverse geocoding |
| `geolocator` | Device location and permissions |
| `http` | HTTP calls to external services, including map/place lookup |
| `url_launcher` | Open external links |
| `crypto` | Cryptographic hashing utilities |
| `cupertino_icons` | Cupertino-style icons |
| `flutter_test` (dev) | Flutter automated testing |
| `flutter_lints` (dev) | Static analysis lint recommendations |


 ## Data Source, Persistence, and State Management

Gather uses **Firebase Authentication** for account registration and identity (UID) and **Cloud Firestore** as its active persistent data source, replacing the local JSON mock data used in earlier development. Data is stored across sessions and shared between authorized users.

| Firestore location | Data |
|---|---|
| `users` | Private user profiles, settings, and friend IDs |
| `user_directory` | Searchable user display names and email addresses |
| `gatherings` | Gathering details, participants, planning state, and finalized results |
| `invitations` | Sender, recipient, gathering reference, and invitation status |
| `votes` | Date/time and place votes |
| `preferences` and gathering preference subcollections | User and gathering-specific planning preferences |
| `gatherings/{id}/places` | Gathering-specific place options |
| `notifications` | In-app notifications and read state |

The app uses the **Repository Pattern** to separate Firebase operations from Flutter screens. Firestore transactions and batch writes coordinate multi-document updates, and Security Rules govern access. Local UI state uses `StatefulWidget`/`setState()`; asynchronous data uses `FutureBuilder` and `StreamBuilder`, with `ValueNotifier` for selected shared notification state. 


## Screenshots

Add representative screenshots from the **final tested build** to `screenshots/` and commit the image files. Replace the placeholders below with actual screenshots; no images are included yet.

| Screen | Screenshot to add |
|---|---|
| Login  | `screenshots/login.png` |
|  Sign Up | `screenshots/signU.png` |
| Home | `screenshots/home.png` |
| Create Gathering | `screenshots/create-gathering.png` |
| Invitations | `screenshots/invitations.png` |
| Date Voting | `screenshots/date-voting.png` |
| Place Voting | `screenshots/place-voting.png` |
| Notifications | `screenshots/notifications.png` |
| Final Gathering Plan | `screenshots/final-plan.png` |


## Testing

### Automated checks

From the project root:

```bash
flutter pub get
flutter analyze
flutter test
```

### Manual main user flow

1. Create or sign in to **Account A** and **Account B**.
2. With Account A, create a gathering with dates, budget, and activities.
3. Invite Account B using its registered email or the friends list.
4. With Account B, open Invitations and accept; confirm the gathering appears and attendance updates.
5. Enter planning preferences and cast date votes using the participating accounts.
6. With the organizer account, end date voting; verify the selected date and in-app voting notifications.
7. Open place voting, cast place votes, and finalize the winning place.
8. Verify the confirmed gathering details and place-voting notification.
9. Open Notifications, mark an item as read, and delete an item; verify the list updates.
10. Repeat with a declined invitation and check that unauthorized users cannot access or modify other users' data.


## Known Limitations / Unsupported Cases

- Email lookup currently requires a complete registered email; prefix suggestions are not supported.
- Notifications are **in-app only**; push alerts when the app is closed are not supported.
- Shareable-link invitations are not part of the current flow.
- Voting finalization, multi-document writes, and Firestore Security Rules need regression and authorization testing, especially with many participants.
- Network connectivity and configured Firebase services are required for live operations.

## Team Contributions and Evidence

| Team member | Verified contribution | Evidence (commit / PR / issue / test record) |
|---|---|---|
| KAWTHAR ALOMRAN | Responsible for user_model.dart and notification_model.dart. Finalized the Login, Sign Up, Profile, Friends, Add Friend, and Delete Friend and connected their user-related functionality to Firebase.  | GitHub Commits|
| MANAR AL ABBAS | Responsible for gathering_model.dart and preference_model.dart. Finalized the Home, Gathering Details, Confirm Gathering Details, Leave Menu, and Notification and connected their data flow to Firebase.| GitHub Commits|
| NABA AL ANTAIF | Responsible for place_model.dart and vote_model.dart. Finalized the Create Gathering, Availability, Preferences, and Place Voting screens and connected their data flow to Firebase. |GitHub Commits |
| NOUR AL SULAIS | Responsible for invitation_model.dart and attendee_model.dart. Finalized the Invitations, Create Gathering Activities and notifications screens and connected their data flow to Firebase. | GitHub Commits| | |


## Sources, Assets, and Licenses

- **Flutter / Dart:** [Flutter](https://flutter.dev/) and [Dart](https://dart.dev/) — see their official licenses.
- **Firebase:** [Firebase documentation](https://firebase.google.com/docs) — service and SDK terms apply.
- **Map data / place search:** If OpenStreetMap data is displayed, attribute **© OpenStreetMap contributors** and 
- **Icons:** Flutter Material/Cupertino icon resources are used; consult the corresponding package and asset licenses.
- **Background image:** `assets/images/background.png` — **[insert creator/source URL and license or confirm original team-owned artwork]**.

Do not claim external assets are original or freely licensed until their provenance has been checked.

## AI-Use Disclosure

AI tools, including ChatGPT, were used as supplementary development support for explaining Flutter/Firebase concepts, suggesting code structure, debugging, and drafting documentation. The team reviewed and adapted AI suggestions and remains responsible for validating, testing, and submitting the final work. This statement should be checked against the team's actual AI usage and any institution-specific disclosure requirements.
