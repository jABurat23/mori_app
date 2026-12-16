import 'package:file_selector/file_selector.dart';

import '../../core/l10n/mori_strings.dart';
import '../../domain/sources/folder_picker.dart';

/// [FolderPicker] backed by the platform's native directory chooser.
///
/// `file_selector` is already a dependency for desktop file dialogs; using it
/// here adds no package and keeps the Browse feature free of plugin imports.
final class FileSelectorFolderPicker implements FolderPicker {
  const FileSelectorFolderPicker();

  @override
  Future<String?> pickDirectory({String? initialDirectory}) {
    return getDirectoryPath(
      initialDirectory: initialDirectory,
      confirmButtonText: MoriStrings.chooseFolder,
      canCreateDirectories: true,
    );
  }
}
