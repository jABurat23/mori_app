import 'dart:io';

/// Prevents two MORI windows from opening the same SQLite database.
///
/// Two processes on one WAL database corrupts it, so this is a correctness requirement,
/// not a nicety. See `docs/DATABASE.md` §2.
///
/// Implementation is a loopback port lock rather than a Win32 named mutex: it needs no
/// native dependency, works in tests, and is reliable enough because the port is
/// MORI-specific. The trade-off is that another process squatting on the port would
/// produce a false positive — acceptable, and logged.
abstract final class SingleInstance {
  static const int _port = 47821;

  static ServerSocket? _socket;

  static bool get isClaimed => _socket != null;

  /// Returns `true` when this process is the primary instance.
  static Future<bool> claim() async {
    if (_socket != null) {
      return true;
    }
    try {
      _socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, _port);
      return true;
    } on SocketException {
      return false;
    }
  }

  static Future<void> release() async {
    await _socket?.close();
    _socket = null;
  }
}
