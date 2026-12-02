import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/mori_strings.dart';
import '../../../shared/icons/mori_icons.dart';
import '../../../shared/widgets/mori_page.dart';

/// The full library grid.
///
/// The `loaded` state needs the Drift database, so only `empty` ships here. The empty
/// state carries no "add" button on purpose: the add flow arrives with the source
/// adapters, and a button that cannot do anything yet is worse than no button.
class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return MoriPage(
      title: MoriStrings.library,
      subtitle: MoriStrings.libraryEmptySubtitle,
      child: const MoriEmptyState(
        icon: MoriIcons.library,
        title: MoriStrings.libraryEmptyTitle,
        message: MoriStrings.libraryEmptyMessage,
      ),
    );
  }
}
