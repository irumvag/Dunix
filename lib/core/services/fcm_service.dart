import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz_data;

/// FCM + Local Notifications service.
///
/// Firebase Messaging is enabled — ensure Firebase.initializeApp() is called
/// before FcmService.init().
class FcmService {
  static final _localNotifications = FlutterLocalNotificationsPlugin();
  static bool _tzInitialized = false;
  static StreamSubscription<String>? _tokenRefreshSub;

  static const _androidChannel = AndroidNotificationChannel(
    'dineix_alerts',
    'DineIX Alerts',
    description: 'Purchase confirmations and redemption updates',
    importance: Importance.high,
  );

  static const _scheduledChannel = AndroidNotificationChannel(
    'dineix_scheduled',
    'DineIX Reminders',
    description: 'Expiry warnings and daily meal reminders',
    importance: Importance.defaultImportance,
  );

  static Future<void> init() async {
    // ── Timezone setup ─────────────────────────────────────────────────────────
    // Uses pure Dart (no native plugin) to find the best matching IANA timezone.
    tz_data.initializeTimeZones();
    try {
      final offsetMinutes = DateTime.now().timeZoneOffset.inMinutes;
      // Walk all known locations and pick the first one whose current UTC offset
      // matches the device's reported offset. Falls back to UTC if none found.
      tz.Location? matched;
      for (final name in tz.timeZoneDatabase.locations.keys) {
        final loc = tz.timeZoneDatabase.locations[name]!;
        final now = tz.TZDateTime.now(loc);
        if (now.timeZoneOffset.inMinutes == offsetMinutes) {
          matched = loc;
          break;
        }
      }
      tz.setLocalLocation(matched ?? tz.UTC);
      _tzInitialized = true;
    } catch (_) {
      _tzInitialized = false;
    }

    // ── Local notifications ───────────────────────────────────────────────────
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    await _localNotifications.initialize(
      settings: const InitializationSettings(android: androidInit, iOS: iosInit),
    );

    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(_androidChannel);
    await androidPlugin?.createNotificationChannel(_scheduledChannel);

    // ── Firebase Messaging ────────────────────────────────────────────────────
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      // Token fetch can fail when Firebase Installations is unreachable
      try {
        final token = await messaging.getToken();
        if (token != null) debugPrint('[FCM] token: $token');
      } catch (e) {
        debugPrint('[FCM] getToken failed (non-fatal): $e');
      }

      // Handle token refresh
      messaging.onTokenRefresh.listen((t) => debugPrint('[FCM] refreshed: $t'));

      // Foreground messages
      FirebaseMessaging.onMessage.listen(_handleForeground);

      // Background / terminated messages
      FirebaseMessaging.onBackgroundMessage(_firebaseBackgroundHandler);

      // Notification tapped while app in background
      FirebaseMessaging.onMessageOpenedApp.listen(_handleTap);

      // Notification tapped while app was terminated
      final initial = await messaging.getInitialMessage();
      if (initial != null) _handleTap(initial);
    } catch (e) {
      debugPrint('[FCM] init failed (non-fatal): $e');
    }
  }

  // ── Save FCM token to Firestore so other users can push to this device ───────
  static Future<void> saveFcmToken(String userId) async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null) return;
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .update({'fcmToken': token});
      debugPrint('[FCM] token saved to Firestore for user $userId');

      // Keep token fresh — cancel any prior subscription first to avoid leaks
      // when the user logs out and a different user logs in.
      await _tokenRefreshSub?.cancel();
      _tokenRefreshSub =
          FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
        FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .update({'fcmToken': newToken});
      });
    } catch (e) {
      debugPrint('[FCM] saveFcmToken failed (non-fatal): $e');
    }
  }

  /// Cancel the FCM token refresh listener. Call on logout so we don't keep
  /// writing tokens to a previous user's doc.
  static Future<void> cancelFcmTokenListener() async {
    await _tokenRefreshSub?.cancel();
    _tokenRefreshSub = null;
  }

  // ── Show a local notification ──────────────────────────────────────────────
  static Future<void> showLocal({
    required String title,
    required String body,
    String? payload,
    String channelId = 'dineix_alerts',
    String channelName = 'DineIX Alerts',
  }) async {
    await _localNotifications.show(
      id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      payload: payload,
    );
  }

  // ── Schedule a notification at a specific time ─────────────────────────────
  static Future<void> _scheduleAt({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    String? payload,
    bool repeatsDaily = false,
  }) async {
    if (!_tzInitialized) return;
    final scheduledTz = tz.TZDateTime.from(scheduledDate, tz.local);
    if (scheduledTz.isBefore(tz.TZDateTime.now(tz.local))) return;

    await _localNotifications.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: scheduledTz,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _scheduledChannel.id,
          _scheduledChannel.name,
          channelDescription: _scheduledChannel.description,
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: false,
          presentSound: true,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: payload,
      matchDateTimeComponents:
          repeatsDaily ? DateTimeComponents.time : null,
    );
  }

  /// Cancel all scheduled notifications associated with a purchase.
  static Future<void> cancelScheduledForPurchase(String purchaseId) async {
    // We use deterministic IDs derived from purchaseId
    final base = _purchaseNotifId(purchaseId);
    await _localNotifications.cancel(id: base);        // 24h expiry warning
    await _localNotifications.cancel(id: base + 1);   // 3-day warning
    await _localNotifications.cancel(id: base + 2);   // daily reminder
  }

  /// Deterministic int ID from a purchase ID string.
  static int _purchaseNotifId(String purchaseId) {
    // Take last 8 hex chars of purchaseId for a stable int
    final hash = purchaseId.hashCode.abs() % 100000;
    return hash * 10; // leaves room for base+1, base+2
  }

  // ── Schedule expiry warning for a package ─────────────────────────────────
  /// Schedules a 24-hour-before reminder + a 3-day-before reminder (if subscription).
  static Future<void> scheduleExpiryWarning({
    required String purchaseId,
    required String packageTitle,
    required String restaurantName,
    required DateTime expiresAt,
    bool isSubscription = false,
  }) async {
    final base = _purchaseNotifId(purchaseId);

    // 24-hour warning
    final warn24 = expiresAt.subtract(const Duration(hours: 24));
    await _scheduleAt(
      id: base,
      title: 'Package Expiring Tomorrow!',
      body: '"$packageTitle" at $restaurantName expires tomorrow. Use it before it\'s gone!',
      scheduledDate: warn24,
      payload: 'my_purchases',
    );

    // 3-day warning for subscriptions
    if (isSubscription) {
      final warn3d = expiresAt.subtract(const Duration(days: 3));
      await _scheduleAt(
        id: base + 1,
        title: 'Subscription Ending in 3 Days',
        body: 'Your "$packageTitle" plan at $restaurantName ends on '
            '${expiresAt.day}/${expiresAt.month}. Renew soon!',
        scheduledDate: warn3d,
        payload: 'my_purchases',
      );
    }
  }

  // ── Schedule daily meal reminder for active subscriptions ─────────────────
  /// Fires every day at 9:00 AM until cancelled.
  static Future<void> scheduleDailyMealReminder({
    required String purchaseId,
    required String packageTitle,
    required String restaurantName,
    required int mealsPerDay,
  }) async {
    final base = _purchaseNotifId(purchaseId);
    // Schedule for today at 09:00 (repeating daily)
    final now = DateTime.now();
    final scheduledTime = DateTime(now.year, now.month, now.day, 9, 0);
    await _scheduleAt(
      id: base + 2,
      title: 'Daily Meal Ready!',
      body: 'You have $mealsPerDay meal${mealsPerDay > 1 ? 's' : ''} '
          'available today at $restaurantName — don\'t forget to use them!',
      scheduledDate: scheduledTime.isBefore(now)
          ? scheduledTime.add(const Duration(days: 1))
          : scheduledTime,
      payload: 'my_purchases',
      repeatsDaily: true,
    );
  }

  // ── Notification triggers ──────────────────────────────────────────────────
  static Future<void> notifyPurchaseConfirmed(String packageTitle) async {
    await Future.delayed(const Duration(milliseconds: 600));
    await showLocal(
      title: 'Purchase Confirmed!',
      body: 'Your "$packageTitle" package is ready. Generate your code when at the restaurant.',
      payload: 'my_purchases',
    );
  }

  static Future<void> notifyCodeGenerated(
      String packageTitle, String code) async {
    await showLocal(
      title: 'Your Code is Ready!',
      body: 'Code for "$packageTitle": $code — show it to the restaurant.',
      payload: 'my_purchases',
    );
  }

  static Future<void> notifyRedemptionSuccess(String packageTitle,
      {int? remaining}) async {
    final extra = remaining != null && remaining > 0
        ? ' $remaining meal${remaining > 1 ? 's' : ''} remaining.'
        : ' All meals used!';
    await showLocal(
      title: 'Meal Redeemed ✓',
      body: '"$packageTitle" code accepted.$extra',
      payload: 'my_purchases',
    );
  }

  /// Fires on the customer's device when payment is confirmed by the owner.
  static Future<void> notifyPaymentConfirmed(String packageTitle) async {
    await showLocal(
      title: 'Payment Confirmed!',
      body: 'Your payment for "$packageTitle" has been confirmed. Generate your code at the restaurant.',
      payload: 'my_purchases',
    );
  }

  /// Fires on the customer's device when payment is rejected by the owner.
  static Future<void> notifyPaymentRejected(String packageTitle) async {
    await showLocal(
      title: 'Payment Not Confirmed',
      body: 'The restaurant could not confirm your payment for "$packageTitle". Please contact them.',
      payload: 'my_purchases',
    );
  }

  /// Fires on the owner's device when a new purchase arrives.
  static Future<void> notifyNewPurchase(
      String packageTitle, double amount) async {
    final formatted = amount.toStringAsFixed(0).replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');
    await showLocal(
      title: 'New Purchase!',
      body: 'A customer bought "$packageTitle" — RWF $formatted received.',
      payload: 'owner_dashboard',
    );
  }

  /// Fires on the owner's device when their KYC is approved/rejected.
  static Future<void> notifyOwnerApproved() async {
    await showLocal(
      title: 'Account Approved!',
      body: 'Your restaurant owner account is now active. Start listing packages.',
    );
  }

  static Future<void> notifyOwnerRejected() async {
    await showLocal(
      title: 'Application Update',
      body: 'Your owner application was not approved. Please contact support for details.',
    );
  }

  /// Fires on admin device when a new owner submits for review.
  static Future<void> notifyAdminNewOwnerRequest(String businessName) async {
    await showLocal(
      title: 'New Owner Request',
      body: '"$businessName" submitted an owner application. Review it in the Admin Panel.',
      payload: 'admin_panel',
    );
  }
}

// ── Background message handler (must be top-level) ────────────────────────────
@pragma('vm:entry-point')
Future<void> _firebaseBackgroundHandler(RemoteMessage message) async {
  final n = message.notification;
  if (n != null) {
    await FcmService.showLocal(title: n.title ?? '', body: n.body ?? '');
  }
}

void _handleForeground(RemoteMessage message) {
  final n = message.notification;
  if (n != null) {
    FcmService.showLocal(title: n.title ?? '', body: n.body ?? '');
  }
}

void _handleTap(RemoteMessage message) {
  final route = message.data['route'] as String?;
  debugPrint('[FCM] tapped, route: $route');
}
