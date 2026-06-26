import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:shoestore_mobile/app.dart';

void main() {
  testWidgets('shows home screen title', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: ShoeStoreApp()),
    );

    expect(find.text('Shoe Store'), findsOneWidget);
    expect(find.text('Catalog coming soon — connect to shoestore API'), findsOneWidget);
  });
}
