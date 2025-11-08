# TODO: Update Mindly App UI to Match MindShift

## Information Gathered

- MindShift UI: Clean, modern, calming with purple-blue gradients (#A46CFF → #6DD5FA primary, #C471F5 → #FA71CD accent), dark text (#1E1E2D primary, #5A5A7A secondary), white cards with shadows, rounded corners, sans-serif fonts (Poppins/Nunito), bottom nav with 4-5 tabs (Home, Community, Goals, Share, etc.), gradient backgrounds, specific screens like Daily Check-In, Track Progress, Community, Adjust Thinking, Guided Meditations, Quick Relief, Take Action, Stay Motivated.
- Current app: Green theme, 6 tabs (Home, Mood, Journal, Habits, Audio, Breathing), needs mapping and UI overhaul.

## Plan

- Update pubspec.yaml: Add google_fonts dependency.
- Modify lib/main.dart: Change ThemeData to MindShift colors (gradients, text colors), update bottom nav to 5 tabs (Home, Community, Goals, Share, Meditations), adjust page mappings (e.g., MoodTracker -> Daily Check-In, Habits -> Goals, AudioTherapy -> Guided Meditations).
- Update individual pages: Add gradient backgrounds (Container with BoxDecoration), style cards (white, shadows, rounded), use new fonts.
- Adapt screens: Rename/tweak existing pages to match MindShift functionalities (e.g., Dashboard as Home, Journal as Community).
- Test: Run app to verify UI changes.

## Dependent Files to be Edited

- pubspec.yaml: Add google_fonts.
- lib/main.dart: Theme, bottom nav, pages.
- lib/assessment_page.dart: Adapt for Daily Check-In if needed.
- Other pages (dashboard, mood_tracker, etc.): UI tweaks for gradients/cards.

## Followup Steps

- Install dependencies: flutter pub get.
- Run app: flutter run.
- Verify on mobile: Build APK and test.
- User feedback: Confirm if matches MindShift.
