# VoiceTodo

VoiceTodo is a Flutter task manager for Android and the web. It supports spoken and
typed task entry, English and Tamil speech, local task storage, due dates, priorities,
categories, recurring weekly reminders, task search, and spoken responses.

## Run

Install Flutter 3.24 or newer, then run these commands from this directory:

```powershell
flutter pub get
flutter test
flutter run -d chrome --web-port=8080
flutter run -d <android-device>
```

For Android builds, install the Android SDK and accept its licenses first. To produce
a release APK, run `flutter build apk --release`.

## Voice, storage, and reminders

- Speech recognition and speech output use the device/browser speech services.
- Chrome and other supported browsers require microphone permission and a secure
  context (HTTPS or localhost). Select English or Tamil in the app before speaking.
- Tasks are stored locally in a Sembast database (app documents on Android, IndexedDB
  in the browser) and are not synced between devices.
- Android schedules local notifications for future task due times. The OS may ask
  permission to record audio and show notifications; denying notification permission
  disables reminders. Web notifications are not yet implemented; browser speech
  recognition support varies by browser.
- The app listens only while open and when the microphone button is pressed; it does
  not provide closed-app hotword activation.

