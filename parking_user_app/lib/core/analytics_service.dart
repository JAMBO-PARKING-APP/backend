import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AnalyticsService {
  static final List<NavigatorObserver> navigatorObservers = [
    _AnalyticsNavigatorObserver(),
  ];

  static Future<void> logEvent({
    required String name,
    Map<String, Object>? parameters,
  }) async {
    if (Firebase.apps.isEmpty) return;
    try {
      await FirebaseAnalytics.instance.logEvent(
        name: name,
        parameters: parameters,
      );
    } on FirebaseException catch (error) {
      debugPrint('Analytics event "$name" failed: $error');
    } on PlatformException catch (error) {
      debugPrint('Analytics event "$name" failed: $error');
    }
  }

  static Future<void> _logScreen(Route<dynamic>? route) async {
    if (route == null || Firebase.apps.isEmpty) return;
    try {
      await FirebaseAnalytics.instance.logScreenView(
        screenName: route.settings.name ?? route.runtimeType.toString(),
        screenClass: route.runtimeType.toString(),
      );
    } on FirebaseException catch (error) {
      debugPrint('Analytics screen tracking failed: $error');
    } on PlatformException catch (error) {
      debugPrint('Analytics screen tracking failed: $error');
    }
  }
}

class _AnalyticsNavigatorObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    AnalyticsService._logScreen(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    AnalyticsService._logScreen(previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    AnalyticsService._logScreen(newRoute);
  }
}
