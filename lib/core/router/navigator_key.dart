import 'package:flutter/material.dart';

/// A global [NavigatorState] key shared between [GoRouter] and [FcmService].
///
/// GoRouter is initialised with this key (see [appRouterProvider]).
/// FcmService uses [navigatorKey.currentContext] to navigate on
/// notification tap — even when the app was terminated and reopened.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
