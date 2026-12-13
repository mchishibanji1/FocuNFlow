# AI Usage Log

**Team:** Marc Chishibanji & Rob Han

## Workflow & Approach
Our team wrote the initial implementation of the features. We used AI (ChatGPT/Claude) as an interactive debugging assistant and code reviewer. The AI was primarily used to help us trace and fix runtime errors, correct Firestore syntax, and guide us through environment configuration issues (like Firebase SHA-1 fingerprints and Android Manifest permissions). 

## Specific Corrections & Debugging (Marc's Features)
*   **Firestore Rules:** We wrote the initial security rules, but used AI to correct the syntax for the `get()` function to securely check group membership for messages.
*   **Flutter State Management:** We used AI to debug and fix `setState() called after dispose()` errors when asynchronous Firebase calls completed after a user navigated away from a screen.
*   **Group Membership Transaction:** We implemented the Firestore `runTransaction` for group joining, and used AI to verify the logic to ensure it correctly prevents capacity race conditions.
*   **UI/Map Fixes:** Used AI to troubleshoot missing parentheses in `ListView` builders and to fix the Room Map rendering logic so states like `STALE` and `UNKNOWN` displayed correctly.

## Verification & Ownership
Both team members have tested all corrected code locally on Android emulators. We verified that the Firestore rules block unauthorized access, and that the capacity transactions work as intended. We have reviewed every line of the corrected code and are fully prepared to explain the logic and modify any owned feature live during the clean-build demo.