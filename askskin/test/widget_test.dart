import 'package:askskin/main.dart';
import 'package:askskin/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('홈 화면이 렌더링된다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
      child: const AskSkinApp(),
    ));
    await tester.pump();
    expect(find.text('AskSkin'), findsOneWidget);
    expect(find.text('피부 촬영 시작'), findsOneWidget);
  });
}
