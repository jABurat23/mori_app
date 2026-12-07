/// Base type for failures the data layer reports to the application layer.
///
/// Not `sealed`: subclasses live in their own files, and callers can add their
/// own failure types without editing this library.
abstract class MoriDataException implements Exception {
  const MoriDataException(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';
}
