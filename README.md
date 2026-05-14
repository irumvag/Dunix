# DineIX — Surplus Meal Marketplace

DineIX is a Flutter mobile app where restaurants sell discounted surplus meal
packages and customers buy them and redeem at the counter via per-meal QR codes.
Roles: **customer**, **owner**, **worker**, **admin**.

- **Customers** browse restaurants, buy meal packages (single or subscription),
  show a 6-character redemption code per meal at the counter.
- **Owners** publish packages, manage their restaurant profile + payment
  details, see real-time analytics, hire **workers** who can scan codes.
- **Workers** are restaurant staff with only the redemption scanner — assigned
  to one restaurant by their owner.
- **Admin** approves owner KYC, manages users, resolves customer disputes.

---

## Tech stack

| Layer | Choice |
|---|---|
| Framework | Flutter 3.41.x / Dart 3.11.x, Material 3 |
| State | `flutter_riverpod` 3.x |
| Routing | `go_router` 17.x with ShellRoutes per role |
| Auth | Firebase Auth (email/password + Google Sign-In) |
| Database | Cloud Firestore |
| File uploads | **Cloudinary** unsigned uploads (no Firebase Storage) |
| Push notifications | `firebase_messaging` + `flutter_local_notifications` |
| QR / scanning | `qr_flutter` (generate), `mobile_scanner` (read) |
| Charts | `fl_chart` |

> Why Cloudinary? Firebase Storage isn't available on the free tier for this
> project. Cloudinary's unsigned uploads (25 GB/mo free) replace it 1-for-1.

---

## Architecture at a glance

```
lib/
  app.dart                     MaterialApp.router + theme
  main.dart                    Firebase.initializeApp + FcmService.init
  firebase_options.dart        (gitignored — generate with `flutterfire configure`)
  core/
    constants/app_colors.dart  Single source of brand colors
    router/app_router.dart     AppRoutes + GoRouter with role-based ShellRoutes
    services/
      cloudinary_storage_service.dart  Unsigned image/doc uploads
      firestore_service.dart            Redemption transactions, slot accounting
      fcm_service.dart                  FCM + scheduled local notifications
      firebase_seed.dart                Dev-only seed (runs if Firestore is empty)
  features/
    auth/        login, register, forgot password, splash
    user/        home, restaurant detail, package detail, checkout, my purchases,
                 dispute submission, profile
    owner/       dashboard, package CRUD, redemption scanner,
                 workers management, transactions history, restaurant form
    worker/      redemption-only scanner
    admin/       user management, owner KYC review, analytics, disputes
  models/        purchase, user, meal_package, restaurant, dispute, analytics
  services/      one interface per domain (auth, package, restaurant, purchase,
                 admin, dispute) + Firebase implementations + factory
```

### Firestore collections

```
users/{uid}      role, ownerStatus, businessName, businessDocumentUrl, restaurantId
                 (workers only), suspended, flagged, fcmToken
restaurants/{id} ownerId, name, address, cuisine, isActive, rating,
                 mtnMomoNumber, airtelMoneyNumber
packages/{id}    restaurantId, title, price, totalSlots, remainingSlots,
                 expiresAt, packageType, mealsPerDay, isActive, imageUrl
purchases/{id}   userId, packageId, restaurantId, amountPaid, status,
                 redemptionCodes[], usedCodes[], quantity, dailyRedemptions{}
disputes/{id}    customerId, ownerId, restaurantId, purchaseId, proofImageUrl,
                 customerNote, status, adminNote
```

Security rules in `firestore.rules` enforce role + ownership + field-level
locking (e.g. owners cannot tamper with `amountPaid` after a purchase exists).

---

## Setup

### Prerequisites

- Flutter 3.41+ (`flutter --version`)
- Android Studio + Android SDK 36, JDK 21
- Firebase CLI (`npm i -g firebase-tools` then `firebase login`)
- `flutterfire_cli` (`dart pub global activate flutterfire_cli`)
- A Cloudinary account (free)

### One-time

```bash
git clone <repo>
cd Duneix
flutter pub get
```

#### Firebase config (gitignored)

```bash
flutterfire configure --project=duneix
```

This regenerates `lib/firebase_options.dart` and `android/app/google-services.json`.

#### Cloudinary

1. Sign up at https://cloudinary.com — free tier
2. Settings → Upload → **Add upload preset**
   - Signing Mode: **Unsigned**
   - Name: `dineix_unsigned`
3. Open `lib/core/services/cloudinary_storage_service.dart` and confirm:
   ```dart
   static const String _cloudName = 'dineix';
   static const String _uploadPreset = 'dineix_unsigned';
   ```
   Replace `_cloudName` with your own cloud name (top of the Cloudinary dashboard).

### Run

```bash
flutter run -d emulator-5554        # Pixel 6 API 36 (pre-configured AVD)
```

Dev seed accounts auto-created on first run (password for all: `Test1234!`):

| Email | Role |
|---|---|
| `admin@test.com` | admin |
| `owner@test.com` | owner (approved) |
| `user@test.com` | customer |

---

## Build

### Verify before building

```bash
flutter analyze --no-pub    # must report 0 issues
```

### Release Android App Bundle (AAB)

The release build is signed with a keystore at `android/app/upload-keystore.jks`
(gitignored). Credentials are in `android/key.properties` (gitignored).

```bash
flutter clean
flutter pub get
flutter build appbundle --release
```

Output: `build/app/outputs/bundle/release/app-release.aab` (~58 MB)

### Release APK (for sideloading / testers)

```bash
flutter build apk --release --split-per-abi
```

Output: `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`

### Keystore — first-time generation

If the keystore is lost, regenerate it (and re-add the new SHA-256 to
Firebase / Google Sign-In):

```bash
keytool -genkey -v \
  -keystore android/app/upload-keystore.jks \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -alias dineix-upload \
  -dname "CN=DineIX, OU=Mobile, O=DineIX, L=Kigali, ST=Kigali, C=RW"
```

Then write `android/key.properties`:

```
storePassword=<your password>
keyPassword=<your password>
keyAlias=dineix-upload
storeFile=upload-keystore.jks
```

The current upload-keystore SHA-256 must be added to Firebase
**Project Settings → Your apps → Android app → Add fingerprint** so Google
Sign-In and Cloud Messaging keep working on release builds.

---

## Deploy

### Firestore rules + indexes

```bash
firebase deploy --only firestore:rules,firestore:indexes
```

### Firebase App Distribution (share AAB with testers)

```bash
firebase appdistribution:distribute build/app/outputs/bundle/release/app-release.aab \
  --app <YOUR_FIREBASE_APP_ID> \
  --groups internal-testers \
  --release-notes "Initial DineIX release: image uploads via Cloudinary, owner workers + transactions, hardened Firestore rules."
```

Find `<YOUR_FIREBASE_APP_ID>` in the Firebase Console → Project Settings →
Your apps → Android app → **App ID** (looks like `1:685814510604:android:...`).

Add tester groups via Firebase Console → App Distribution → Testers & Groups.

### Google Play Store (production)

1. Open https://play.google.com/console
2. Create a new app with package name `com.dineix.duneix`
3. Set up the Internal testing track
4. Upload `app-release.aab`
5. Add the SHA-256 fingerprint above to Firebase Project Settings so Google
   Sign-In keeps working once Play App Signing wraps your upload key

---

## Cloudinary — what gets stored

Folder structure (so you can find / delete uploads from the Media Library):

```
restaurant_images/{restaurantId}/{timestamp}_{filename}
package_images/{packageId}/{timestamp}_{filename}
business_documents/{userId}/{timestamp}_{filename}    (owner KYC)
dispute_proofs/{customerId}/{disputeId}/{timestamp}_{filename}
```

Deletion is a no-op (unsigned uploads can't delete via the client). Old assets
sit in Cloudinary until you remove them manually from the Media Library.

---

## Conventions (strict)

- **Colors:** always `AppColors.*`, never raw hex.
- **Alpha:** `color.withValues(alpha: 0.12)` — never `withOpacity` (deprecated).
- **Routes:** `context.go(AppRoutes.home)` / `context.push(...)` — never
  hardcode path strings.
- **Service access:** through Riverpod providers (`packageServiceProvider`
  etc.), never instantiate `FirebaseFooService` directly in UI.
- **Async providers:** wrap with `.when(data:, loading:, error:)` — they return
  `AsyncValue`, not raw data.
- **Quantities:** `PurchaseModel.quantity` can exceed 1. `redemptionCodes` /
  `usedCodes` are parallel lists. Status flips to `redeemed` only when
  `usedCodes.length == quantity`.
- **Fire-and-forget:** wrap with `unawaited(...)` so the `unawaited_futures`
  lint stays clean.

---

## Troubleshooting

| Symptom | Fix |
|---|---|
| `Missing class com.google.android.play.core.*` at R8 step | Already handled in `android/app/proguard-rules.pro` (`-dontwarn com.google.android.play.core.**`). |
| Image upload fails with "Upload preset not found" | Preset name in `cloudinary_storage_service.dart` doesn't match the one in your Cloudinary dashboard. |
| Image upload fails with "Invalid cloud_name" | `_cloudName` in `cloudinary_storage_service.dart` doesn't match the value shown at the top of your Cloudinary dashboard. |
| Google Sign-In silently fails on release build | The release SHA-256 isn't in Firebase. Add it: Project Settings → Your apps → Android → Add fingerprint. |
| Splash hangs forever | `firebase_options.dart` is missing — re-run `flutterfire configure`. |
| Owner can't create packages | They have no restaurant. Owner Dashboard shows a "Setup restaurant" card on first launch. |
| Worker dashboard shows "Not assigned" | Owner must invite them via Workers screen, using the exact email of an existing DineIX account. |

---

## Project status

- ✅ Hardened Firestore rules (field-level locking on packages/purchases,
  ownership checks, dispute visibility)
- ✅ Cloudinary uploads for restaurant/package/dispute/KYC images
- ✅ FCM + scheduled local notifications
- ✅ Subscription-style packages with daily redemption limits
- ✅ Per-meal QR redemption with race-free Firestore transactions
- ✅ Admin tools: pending owner approvals, user suspension, disputes
- ✅ Owner tools: workers management, transactions history, real-time analytics
- ✅ Release AAB signed and ready for Play Store / App Distribution

---

## License

Educational project — University of Rwanda, Mobile and System Design, 2026.
