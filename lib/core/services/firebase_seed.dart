import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Seeds Firestore with initial data for development.
///
/// Strategy:
///   • Users/restaurant: only created when the `users` collection is empty.
///   • Packages: seeded independently if the `packages` collection is empty,
///     even when users already exist (so re-seeding packages is safe after a
///     Firestore wipe of just that collection).
///
/// Seeded accounts (password: Test1234! for all):
///   admin@test.com   — admin
///   owner@test.com   — approved owner (Bob Nkurunziza / Nkuru Foods Ltd)
///   user@test.com    — regular user
class FirebaseSeed {
  static final _db = FirebaseFirestore.instance;
  static final _auth = FirebaseAuth.instance;

  static Future<void> seedIfEmpty() async {
    try {
      final userSnap = await _db.collection('users').limit(1).get();
      final restSnap = await _db.collection('restaurants').limit(1).get();
      final pkgSnap  = await _db.collection('packages').limit(1).get();

      if (userSnap.docs.isEmpty) {
        debugPrint('[Seed] Seeding Firestore (fresh)...');
        await _seedUsers();
        // Sign in as the owner so Firestore rules allow restaurant creation
        await _signInAsOwner();
        await _seedRestaurant();
        await _seedPackages();
        await _auth.signOut(); // always sign out after seeding
        debugPrint('[Seed] Done.');
      } else if (restSnap.docs.isEmpty) {
        debugPrint('[Seed] Re-seeding restaurant + packages...');
        await _signInAsOwner();
        await _seedRestaurant();
        await _seedPackages();
        await _auth.signOut();
        debugPrint('[Seed] Restaurant + packages done.');
      } else if (pkgSnap.docs.isEmpty) {
        debugPrint('[Seed] Re-seeding packages...');
        await _signInAsOwner();
        await _seedPackages();
        await _auth.signOut();
        debugPrint('[Seed] Packages done.');
      } else {
        debugPrint('[Seed] Already seeded — skipping.');
      }
    } catch (e) {
      debugPrint('[Seed] Error: $e');
    }
  }

  static Future<void> _signInAsOwner() async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: 'owner@test.com',
        password: 'Test1234!',
      );
    } catch (e) {
      debugPrint('[Seed] Could not sign in as owner for seeding: $e');
    }
  }

  // ── Users ──────────────────────────────────────────────────────────────────
  static Future<void> _seedUsers() async {
    final seedAccounts = [
      {
        'email': 'admin@test.com',
        'data': {
          'name': 'Carol Mukagatare',
          'email': 'admin@test.com',
          'phone': '+250 788 003 003',
          'role': 'admin',
          'suspended': false,
          'createdAt': DateTime.now().toIso8601String(),
        },
      },
      {
        'email': 'owner@test.com',
        'data': {
          'name': 'Bob Nkurunziza',
          'email': 'owner@test.com',
          'phone': '+250 788 002 002',
          'role': 'owner',
          'ownerStatus': 'approved',
          'businessName': 'Nkuru Foods Ltd',
          'businessRegistrationNumber': 'RW-2024-001',
          'suspended': false,
          'createdAt': DateTime(2024, 6, 1).toIso8601String(),
        },
      },
      {
        'email': 'user@test.com',
        'data': {
          'name': 'Alice Uwimana',
          'email': 'user@test.com',
          'phone': '+250 788 001 001',
          'role': 'user',
          'suspended': false,
          'createdAt': DateTime.now().toIso8601String(),
        },
      },
    ];

    for (final account in seedAccounts) {
      try {
        final cred = await _auth.createUserWithEmailAndPassword(
          email: account['email'] as String,
          password: 'Test1234!',
        );
        await _db
            .collection('users')
            .doc(cred.user!.uid)
            .set(account['data'] as Map<String, dynamic>);
        debugPrint('[Seed] Created user: ${account['email']}');
      } catch (e) {
        debugPrint('[Seed] Skipping ${account['email']}: $e');
      }
    }
  }

  // ── Restaurant ─────────────────────────────────────────────────────────────
  static Future<String?> _getOwnerUid() async {
    final snap = await _db
        .collection('users')
        .where('email', isEqualTo: 'owner@test.com')
        .limit(1)
        .get();
    return snap.docs.isEmpty ? null : snap.docs.first.id;
  }

  static Future<void> _seedRestaurant() async {
    final ownerUid = await _getOwnerUid();
    if (ownerUid == null) return;

    final rRef = _db.collection('restaurants').doc();
    await rRef.set({
      'ownerId': ownerUid,
      'name': "Bob's Kigali Kitchen",
      'description':
          'Authentic Rwandan and international cuisine in the heart of Kigali.',
      'address': 'KG 7 Ave, Kicukiro, Kigali',
      'cuisine': 'Rwandan',
      'isActive': true,
      'rating': 4.3,
    });
    debugPrint('[Seed] Created restaurant: ${rRef.id}');
  }

  // ── Packages ───────────────────────────────────────────────────────────────
  static Future<void> _seedPackages() async {
    final ownerUid = await _getOwnerUid();
    if (ownerUid == null) {
      debugPrint('[Seed] Owner not found — cannot seed packages.');
      return;
    }

    // Find the owner's restaurant
    final rSnap = await _db
        .collection('restaurants')
        .where('ownerId', isEqualTo: ownerUid)
        .limit(1)
        .get();
    if (rSnap.docs.isEmpty) {
      debugPrint('[Seed] Restaurant not found — cannot seed packages.');
      return;
    }

    final restaurantId   = rSnap.docs.first.id;
    final restaurantName = rSnap.docs.first.data()['name'] as String? ??
        "Bob's Kigali Kitchen";

    final now = DateTime.now();
    final packages = [
      // ── 1 ──────────────────────────────────────────────────────────────────
      {
        'restaurantId': restaurantId,
        'restaurantName': restaurantName,
        'title': 'Lunch Special',
        'description': 'Classic Rwandan lunch: rice, beans, plantain & soft drink.',
        'price': 4500.0,
        'totalSlots': 20,
        'remainingSlots': 20,
        'expiresAt': now.add(const Duration(days: 30)).toIso8601String(),
        'includedItems': ['Rice & beans', 'Plantain', 'Soft drink'],
        'isActive': true,
        'discountPercent': 10,
        'packageType': 'oneTime',
        'mealsPerDay': 1,
      },
      // ── 2 ──────────────────────────────────────────────────────────────────
      {
        'restaurantId': restaurantId,
        'restaurantName': restaurantName,
        'title': 'Dinner Combo',
        'description': 'Grilled tilapia with ugali and fresh garden salad.',
        'price': 8000.0,
        'totalSlots': 15,
        'remainingSlots': 15,
        'expiresAt': now.add(const Duration(days: 14)).toIso8601String(),
        'includedItems': ['Grilled tilapia', 'Ugali', 'Fresh salad'],
        'isActive': true,
        'discountPercent': 15,
        'packageType': 'oneTime',
        'mealsPerDay': 1,
      },
      // ── 3 ──────────────────────────────────────────────────────────────────
      {
        'restaurantId': restaurantId,
        'restaurantName': restaurantName,
        'title': 'Breakfast Box',
        'description': 'Start your day right: eggs, bread, juice and a piece of fruit.',
        'price': 3000.0,
        'totalSlots': 25,
        'remainingSlots': 25,
        'expiresAt': now.add(const Duration(days: 21)).toIso8601String(),
        'includedItems': ['Scrambled eggs', 'Bread & butter', 'Fresh juice', 'Fruit'],
        'isActive': true,
        'discountPercent': 5,
        'packageType': 'oneTime',
        'mealsPerDay': 1,
      },
      // ── 4 ──────────────────────────────────────────────────────────────────
      {
        'restaurantId': restaurantId,
        'restaurantName': restaurantName,
        'title': 'Weekly Lunch Pass',
        'description':
            'Enjoy a Rwandan lunch every day for a full week. Save big compared to daily pricing.',
        'price': 25000.0,
        'totalSlots': 10,
        'remainingSlots': 10,
        'expiresAt': now.add(const Duration(days: 7)).toIso8601String(),
        'includedItems': [
          'Daily Rwandan lunch',
          'Choice of starch',
          'Soft drink',
        ],
        'isActive': true,
        'discountPercent': 20,
        'packageType': 'weekly',
        'mealsPerDay': 1,
      },
      // ── 5 ──────────────────────────────────────────────────────────────────
      {
        'restaurantId': restaurantId,
        'restaurantName': restaurantName,
        'title': 'Family Feast Pack',
        'description':
            'Large sharing portions for 4: brochettes, chips, grilled chicken and two drinks.',
        'price': 22000.0,
        'totalSlots': 8,
        'remainingSlots': 8,
        'expiresAt': now.add(const Duration(days: 10)).toIso8601String(),
        'includedItems': [
          'Brochettes (12 pcs)',
          'Grilled chicken (half)',
          'Chips',
          '2× soft drinks',
        ],
        'isActive': true,
        'discountPercent': 12,
        'packageType': 'oneTime',
        'mealsPerDay': 1,
      },
    ];

    for (final pkg in packages) {
      final pRef = await _db.collection('packages').add(pkg);
      debugPrint('[Seed] Created package: ${pkg['title']} (${pRef.id})');
    }
  }
}
