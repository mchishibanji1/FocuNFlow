# focusnflow

**Georgia State University - Mobile App Development Final Project**
*Team: Marc Chishibanji & Rob Han*

## Project Overview
FocusNFlow helps GSU students find available study rooms on a live campus map, form course study groups, and plan coursework around deadlines. Built with Flutter and Firebase.

## How to Build and Run
1. Run `flutter pub get` to install dependencies.
2. Connect an Android emulator or device.
3. Run `flutter run` (or build a release APK using `flutter build apk --release`).

## Team Contributions
*   **Marc Chishibanji:** Lead on Authentication (verified campus email), Room Discovery (Flutter Map, filters, states), Group Membership (capacity transactions, leave/join), and Messaging (soft delete, offline retry).
*   **Rob Han:** Lead on Profile Availability, Session Coordination, Shared Focus Timer, and the AI Study Scheduler.

## Firebase Services Used
*   **Authentication:** Verified campus email sign-in.
*   **Firestore:** Real-time data for rooms, groups, and messaging. Security rules enforce that only active members can read messages.
*   **Remote Config:** Gates the simulated occupancy feed.
*   **Analytics & Crashlytics:** Tracking user flows and release crashes.
