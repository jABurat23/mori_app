import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/mori_strings.dart';
import '../../../shared/icons/mori_icons.dart';
import '../../../shared/widgets/mori_page.dart';

/// Where a reading session is resumed.
///
/// Empty until the database exists: there is nothing to continue, and inventing sample
/// cards would misrepresent how far the app has come.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return MoriPage(
      title: MoriStrings.home,
      subtitle: MoriStrings.tagline,
      child: const MoriEmptyState(
        icon: MoriIcons.bookmarkSimple,
        title: MoriStrings.homeEmptyTitle,
        message: MoriStrings.homeEmptyMessage,
      ),
    );
  }
}
