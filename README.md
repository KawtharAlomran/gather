# Gather
## Problem
Organizing social gatherings can be challenging because communication, invitations, scheduling, and group decisions are often managed across multiple platforms, making the planning process time-consuming and unorganized.

## Solution
Gather is a Flutter mobile application that provides a centralized platform for planning social gatherings. It allows users to create gatherings, invite friends, share preferences, vote on dates and places, and manage participants. The application uses Firebase Authentication and Cloud Firestore for secure user authentication and persistent data storage.


## Final Feature List and Current Status

| Feature | Priority | Status |
|---|---|---|
| Login and sign up | Essential | Implemented |
| Creating new gatherings | Essential | Implemented |
| Inviting members through email search or friends list | Essential | Implemented |
| Collecting and comparing members' available dates and times | Essential | Implemented |
| Collecting members' locations, preferences, and activities | Essential | Implemented |
| Recommending suitable places based on the group's requirements | Essential | Implemented |
| Allowing members to vote on proposed dates, times, and locations | Essential | Implemented |
| Displaying the final gathering plan in one organized place | Essential | Implemented |
| Attendance and participant tracking | Essential | Implemented |
| Accepting and rejecting invitations | Essential | Implemented |
| Viewing user profile information | Optional | Implemented |
| Editing profile picture | Optional | Implemented |
| Adding and deleting friends | Optional | Implemented |
| Help & Support | Optional | Implemented |
| Contact Us | Optional | Implemented |
| Logging out | Essential | Implemented |
| Viewing notifications | Essential | Implemented |


## Setup/Run Steps
1. Clone the repository:
git clone https://github.com/KawtharAlomran/gather.git

2. Install the dependencies:
flutter pub get

3. Connect an Android device or start an Android emulator.

4. Run the application:
flutter run

5. Use the following test account:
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
| `flutter_test` | Flutter automated testing |
| `flutter_lints` | Static analysis lint recommendations |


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


### State-management approach

Gather uses Flutter’s built-in state-management mechanisms. StatefulWidget and setState manage local screen state, such as selected dates, form values, loading indicators, and error messages.
 Shared persistent data is stored in Cloud Firestore. Firestore snapshot listeners and StreamBuilder update the relevant interfaces when gatherings, invitations, votes, preferences, or notifications change. Some screens also reload data after an operation or navigation result.
The notification badge uses a shared ValueNotifier<Set < String> in NotificationReadState. A ValueListenableBuilder updates the badge when the unread notification state changes.



### Persistence Approach

Gather uses Cloud Firestore for persistent cloud-based data storage. User profiles, gatherings, invitations, preferences, votes, and notifications are stored in Firestore, allowing data to remain available after the application is closed or restarted.
Firebase Authentication maintains user authentication sessions, allowing users to stay signed in across application restarts.
Firestore also supports real-time data synchronization, ensuring that changes to gatherings, participants, and notifications are reflected in the application.

 


## Screenshots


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

### Automated test

From the project root:

```bash
flutter pub get
flutter analyze
flutter test --reporter expanded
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

## Known Limitations / Unsupported Cases

- Email lookup currently requires a complete registered email; prefix suggestions are not supported.
- Notifications are in-app only; push alerts when the app is closed are not supported.
- Shareable-link invitations are not part of the current flow.
- Voting finalization, multi-document writes, and Firestore Security Rules need regression and authorization testing, especially with many participants.
- Network connectivity and configured Firebase services are required for live operations.
- Recommended places depend on third-party OpenStreetMap Overpass API services. The API may be unavailable, slow, rate-limited, or return incomplete/outdated place data. If the API fails, only user-suggested places are displayed.
- Recommended place retrieval is supported on Android and iOS devices only. It may not work on the web version because browser CORS restrictions can block requests to the external OpenStreetMap Overpass API.
 - Limited activity support: Place recommendations support only Restaurant, Cinema, Cafe, Park, Museum, Shopping Mall, Bowling, and Gym. If a user selects an activity outside this list, the application displays restaurant recommendations by default instead of places matching that activity.

## Team Contributions and Evidence

| Team member | Verified contribution | Evidence  |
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
- **Background image:** `assets/images/background.png`.

Do not claim external assets are original or freely licensed until their provenance has been checked.

## AI-Use Disclosure

AI tools were used as supplementary support during development. They assisted with explaining Flutter and Firebase concepts, suggesting code structure, identifying minor errors, and improving documentation. All suggestions were reviewed, adapted, tested, and integrated by the team.