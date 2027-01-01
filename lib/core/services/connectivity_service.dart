import 'package:connectivity_plus/connectivity_plus.dart';

/// Reports device network interface availability.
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

  Stream<bool> get onNetworkChanged =>
      _connectivity.onConnectivityChanged.map(_hasConnection).distinct();
}
