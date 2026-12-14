# FocusNFlow - Campus Study Organizer
**Team:** Marc Chishibanji & Rob Han

## Required Submission Links
*   **Presentation Video:** https://youtu.be/8-JApFqhC4w 
*   **PowerPoint Deck:** (https://docs.google.com/presentation/d/1MVL9fFoGZUAo5JwVZ7C2m-EHy3ZARP350TKxKn3p0-A/edit?usp=sharing) 
*   **Tested APK:** https://drive.google.com/file/d/1RHrBq7r62NdC1i9-RjVefnuYTOignXgG/view?usp=sharing 

**Target Environment:** Android 14 (API 34) - Tested on Pixel 7 Emulator.

## Installation Steps
1. Download the `FocusNFlow_TeamFocusNFlow_FinalAPK.apk` file to an Android device.
2. Enable "Install from Unknown Sources" in your device settings.
3. Tap the APK file to install and run the app.# focusnflow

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
