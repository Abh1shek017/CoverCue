import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

/// Reports device network interface availability and lightweight internet
/// reachability probing.
///
/// Note: A connected Wi-Fi/cellular interface does not guarantee reachable
/// internet; always pair this with real request timeouts and error handling.
class ConnectivityService {
  ConnectivityService({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  bool _hasConnection(List<ConnectivityResult> results) {
    return results.any((result) => result != ConnectivityResult.none);
  }

  Future<bool> hasNetworkInterface() async {
    try {
      final results = await _connectivity.checkConnectivity();
      return _hasConnection(results);
    } catch (_) {
      return false;
    }
  }

  /// Checks both interface state and a short DNS reachability probe so
  /// captive-portal or dead Wi-Fi connections are treated honestly as offline.
  Future<bool> hasReachableInternet({
    Duration timeout = const Duration(seconds: 3),
  }) async {
    final hasInterface = await hasNetworkInterface();
    if (!hasInterface) return false;
    if (kIsWeb) return true;

    try {
      final result =
          await InternetAddress.lookup('firebase.google.com').timeout(timeout);
      return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Stream<bool> get onNetworkChanged =>
      _connectivity.onConnectivityChanged.map(_hasConnection).distinct();
}
