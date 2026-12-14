/// Asks the user for a folder on disk.
///
/// Kept as a tiny domain interface so Browse never depends on
/// `file_selector`: production uses the native dialog, widget tests inject a
/// fake that returns a fixture path (or `null` for cancel). The interface is
/// pure Dart, so it belongs in `lib/domain` alongside the source contract.
abstract interface class FolderPicker {
  /// Opens the native folder chooser.
  ///
  /// Returns the chosen absolute path, or `null` when the user cancelled.
  /// [initialDirectory] is a hint only: the platform may ignore it, and it is
  /// never validated here. Existence and readability are the caller's job
  /// before the path is persisted.
  Future<String?> pickDirectory({String? initialDirectory});
}
