# Gather

Gather is a Flutter mobile application that helps users plan group gatherings in an organized and collaborative way.

## Project purpose

Planning a group gathering can be difficult because people may have different schedules, locations, preferences, and budgets. Gather provides a shared application where users can create gatherings, invite others, share their preferences, and participate in group decisions.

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

## Implemented Phase 3 features

- User registration, login, and password reset.
- Creating and managing gatherings.
- Searching for users and sending invitations.
- Accepting and declining invitations.
- Adding and removing friends.
- Collecting participants' locations, preferences, and activities.
- Date and place voting.
- Finalizing gathering dates and places.
- Displaying gathering participants and final plans.
- Managing user profiles.
- Viewing, reading, and deleting in-app notifications.

## Packages and purpose

The following packages are included in the Flutter project.
 
### Dependencies
 
## Packages and Purpose

| Package | Purpose |
|---|---|
| `flutter` | Builds the mobile application and provides UI components. |
| `crypto` | Provides cryptographic hashing functions. |
| `table_calendar` | Provides interactive calendar components for date selection. |
| `cupertino_icons` | Provides iOS-style icons. |
| `flutter_map` | Displays interactive maps. |
| `latlong2` | Handles geographical coordinates and distance calculations. |
| `geocoding` | Converts addresses into coordinates and vice versa. |
| `geolocator` | Retrieves device location and manages location permissions. |
| `firebase_core` | Initializes Firebase services. |
| `firebase_auth` | Handles user registration, login, and authentication. |
| `cloud_firestore` | Stores, retrieves, and updates application data. |
| `firebase_storage` | Provides cloud storage for files and images. |
| `cloud_functions` | Enables communication with Firebase Cloud Functions. |
| `http` | Handles HTTP requests to external APIs. |
| `url_launcher` | Opens external URLs and supported applications. |

### Development Dependencies

| Package | Purpose |
|---|---|
| `flutter_test` | Provides tools for testing Flutter applications. |
| `flutter_lints` | Provides recommended Dart and Flutter coding standards. |

### Built-in Dart and Flutter Libraries
 
| Library | Purpose |
|---|---|
| `flutter/material.dart` | Provides Material Design widgets and navigation. |
| `flutter/services.dart` | Supports clipboard operations and loading local assets. |
| `dart:convert` | Encodes and decodes JSON data. |
| `dart:async` | Supports asynchronous operations and timers. |
| `dart:math` | Provides random number generation for temporary invitation links. |

## Data Source

Gather uses Firebase Authentication and Cloud Firestore as its backend. 

**Firebase Authentication** handles account registration, login, password resets, and unique user IDs (UIDs). These UIDs link authenticated users to their Firestore records.

**Cloud Firestore** stores the application's data in collections:

- **`users`:** Private user profiles, names, email addresses, account settings, and saved friend IDs.
- **`user_directory`:** Searchable names and email addresses used to find registered users for invitations and friends lists.
- **`gatherings`:** Gathering titles, organizers, participant IDs, budgets, activities, date ranges, planning status, and finalized voting results.
- **`invitations`:** Inviter and invitee IDs, related gathering IDs, invitation details, and statuses such as pending, accepted, and declined.
- **`preferences`:** User planning preferences, including availability and location-related choices. Some gathering-specific preferences are stored in subcollections.
- **`votes`:** Votes cast by participants for date/time options and places.
- **`notifications`:** In-app invitation and voting notifications, including each recipient and read status.

## known issues
- Email search currently requires entering a complete email address.
- Notifications are available inside the application only; push notifications are not implemented.

## AI-use disclosure
AI tools were used as supplementary support during the development of this project. They assisted with explaining Flutter concepts, suggesting code structure, identifying and resolving minor errors. All generated suggestions were reviewed, adapted, tested, and integrated by the team. The team remains responsible for the final implementation and submitted work.

## Project Structure

```text
gather/
├── .dart_tool/
├── android/
├── assets/
│   └── images/
│       └── background.png
├── build/
├── ios/
├── lib/
│   ├── data/
│   │   ├── repositories/
│   │   │   ├── attendance_repository.dart
│   │   │   ├── gather_repository.dart
│   │   │   ├── gathering_details_repository.dart
│   │   │   ├── invitation_repository.dart
│   │   │   ├── place_repository.dart
│   │   │   ├── preference_repository.dart
│   │   │   └── user_repository.dart
│   │   ├── attendance.json
│   │   ├── gatherings.json
│   │   ├── invitations.json
│   │   ├── notification.json
│   │   ├── places.json
│   │   └── users.json
│   ├── models/
│   │   ├── attendee_model.dart
│   │   ├── gathering_model.dart
│   │   ├── invitation_model.dart
│   │   ├── notification_model.dart
│   │   ├── place_model.dart
│   │   ├── preference_model.dart
│   │   ├── user_model.dart
│   │   └── vote_model.dart
│   ├── Navigation/
│   │   ├── BottomNavigation.dart
│   │   └── gathering_navigation.dart
│   ├── Pages/
│   │   ├── confirmed_gather_page.dart
│   │   ├── create_gathering_screen.dart
│   │   ├── friends_screen.dart
│   │   ├── gathering_details_screen.dart
│   │   ├── home_page.dart
│   │   ├── InvitationPage.dart
│   │   ├── invitee_gather_details_screen.dart
│   │   ├── language_screen.dart
│   │   ├── location_preference_screen.dart
│   │   ├── login_screen.dart
│   │   ├── NotificationPage.dart
│   │   ├── place_voting_screen.dart
│   │   ├── profile_screen.dart
│   │   ├── signup_page.dart
│   │   └── time_preference_screen.dart
│   ├── shared_widgets/
│   │   ├── app_button.dart
│   │   ├── app_card.dart
│   │   ├── app_dialog.dart
│   │   ├── app_message.dart
│   │   ├── app_search_field.dart
│   │   ├── app_text_field.dart
│   │   ├── email_invite_widget.dart
│   │   ├── friends_invite_widget.dart
│   │   ├── gathering_detail_widgets.dart
│   │   ├── gathering_vote_selection.dart
│   │   ├── invite_method_tabs.dart
│   │   └── link_invite_widget.dart
│   ├── states/
│   │   └── notification_read_state.dart
│   ├── theme/
│   │   └── app_theme.dart
│   └── main.dart
├── linux/
├── macos/
├── test/
│   └── widget_test.dart
├── web/
├── windows/
├── .flutter-plugins-dependencies
├── .gitignore
├── .metadata
├── pubspec.yaml
└── README.md
```

## Technologies
- Flutter
- Dart