# DineIX — Claude Code Project Config

## Skill

Always load the `/dineix` skill at the start of every session before touching any code.
This skill contains the full architecture, conventions, and run commands for this repo.

## Folder Ignores (token optimization)

Do NOT read or search inside these directories — they contain generated/compiled artifacts:

- `build/`
- `android/app/build/`
- `android/.gradle/`
- `.dart_tool/`
- `.gradle/`
- `ios/Pods/`
- `ios/.symlinks/`
- `ios/Runner.xcworkspace/`
- `.idea/`
- `coverage/`

When searching, scope to `lib/` unless the task explicitly requires Android/iOS native code.

## Commit Messages

Do NOT add `Co-Authored-By` lines to commits in this repository.
Commit messages should be concise and describe the change. No attribution trailers.

## Quick Commands

```bash
flutter pub get
flutter analyze --no-pub        # must be 0 errors before commit
flutter run -d emulator-5554    # Pixel 6 API 36
```

## Firebase

- Project ID: `duneix`
- Only backend — no REST API, no mock mode in production
- Security rules: `firestore.rules` at project root
- Deploy rules: `firebase deploy --only firestore:rules`

## Test Accounts (password: `Test1234!` for all)

| Email | Role |
|---|---|
| `admin@test.com` | admin |
| `owner@test.com` | owner (approved) |
| `user@test.com` | regular user |
