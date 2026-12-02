import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mori/app/mori_app.dart';

void main() {
  testWidgets('app boots and renders the wordmark', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MoriApp()));
    await tester.pumpAndSettle();

    expect(find.text('MORI'), findsOneWidget);
    expect(find.text('Your library. Your pace.'), findsOneWidget);
  });
}
