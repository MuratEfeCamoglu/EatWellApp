import 'package:denge/data/app_state.dart';
import 'package:denge/data/models.dart';
import 'package:denge/router.dart';
import 'package:denge/screens/settings/settings_screen.dart';
import 'package:denge/theme/app_theme.dart';
import 'package:denge/widgets/liquid_glass_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/food_log_entry_test.dart' show menemen;
import '../../helpers/fake_auth_service.dart';
import '../../helpers/fake_sync_backend.dart';

void main() {
  late AppState state;
  var dark = false;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'setup_complete': true,
      'user_name': 'Ayşe',
    });
    state = AppState.forTesting()..clock = () => DateTime(2026, 10, 7, 12);
  });

  Future<void> pumpSettings(WidgetTester tester) async {
    await tester.runAsync(() async {
      await state.load();
      await state.addFoodToMeal(MealType.lunch, menemen, 1);
    });
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
          theme: dark ? AppTheme.dark() : AppTheme.light(),
          home: const SettingsScreen(),
          routes: {
            AppRoutes.onboarding: (_) =>
                const Scaffold(body: Text('karşılama')),
            AppRoutes.main: (_) => const Scaffold(body: Text('ana sayfa')),
          },
        ),
      ),
    );
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Bu cihazdaki verileri sil'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
  }

  testWidgets('cancelling the dialog keeps everything', (tester) async {
    await pumpSettings(tester);
    await tester.tap(find.text('Bu cihazdaki verileri sil'));
    await tester.pumpAndSettle();
    expect(find.byType(LiquidGlassAlertDialog), findsOneWidget);

    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(state.setupComplete, isTrue);
    expect(state.todayEntries, hasLength(1));
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('confirming wipes the data and returns to the welcome screen', (
    tester,
  ) async {
    await pumpSettings(tester);
    await tester.tap(find.text('Bu cihazdaki verileri sil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sil'));
    await tester.pumpAndSettle();

    expect(find.text('karşılama'), findsOneWidget);
    expect(find.byType(SettingsScreen), findsNothing);
    expect(state.setupComplete, isFalse);
    expect(state.todayEntries, isEmpty);
    expect(state.user.name, '');
  });

  group('signed in', () {
    late FakeSyncBackend cloud;

    // Her profile isn't set up, the offline one is: leaving lands on Home.
    Future<void> pumpSignedIn(WidgetTester tester, {bool consent = true}) async {
      cloud = FakeSyncBackend();
      state
        ..auth = (FakeAuthService()..addUser('ayse@ornek.test', 'deneme123'))
        ..syncBackend = cloud;
      await tester.runAsync(() async {
        await state.load();
        await state.signIn(email: 'ayse@ornek.test', password: 'deneme123');
        if (consent) await state.giveCloudConsent();
      });
      await pumpSettings(tester);
    }

    // A failed sync leaves a retry timer; end it inside the test.
    void signedInTest(String name, WidgetTesterCallback body) =>
        testWidgets(name, (tester) async {
          await body(tester);
          await tester.pumpWidget(const SizedBox());
          state.dispose();
        });

    Future<void> tapText(WidgetTester tester, String text) async {
      await tester.ensureVisible(find.text(text).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(text).last);
      await tester.pumpAndSettle();
    }

    signedInTest('signing out needs no second question once all is sent', (
      tester,
    ) async {
      await pumpSignedIn(tester);
      await tapText(tester, 'Çıkış yap');
      expect(find.textContaining('buluta gönderilir'), findsOneWidget);
      await tapText(tester, 'Çıkış yap');
      expect(state.isSignedIn, isFalse);
      expect(find.byType(SettingsScreen), findsNothing);
      expect(find.text('Çıkış yapıldı'), findsOneWidget);
    });

    signedInTest('unsent records: staying is possible, so is leaving', (
      tester,
    ) async {
      await pumpSignedIn(tester);
      cloud.failWith = Exception('offline');
      await tapText(tester, 'Çıkış yap');
      await tapText(tester, 'Çıkış yap');
      expect(find.text('Son kayıtların gönderilemedi'), findsOneWidget);
      await tapText(tester, 'Vazgeç');
      expect(state.isSignedIn, isTrue);

      await tapText(tester, 'Çıkış yap');
      await tapText(tester, 'Çıkış yap');
      await tapText(tester, 'Yine de çık');
      expect(state.isSignedIn, isFalse);
      expect(find.text('Çıkış yapıldı'), findsOneWidget);
    });

    signedInTest('without backup the question says so', (tester) async {
      await pumpSignedIn(tester, consent: false);
      await tapText(tester, 'Çıkış yap');
      expect(find.textContaining('yedeklemen kapalı'), findsOneWidget);
    });

    signedInTest('the account is deleted only after confirming', (tester) async {
      await pumpSignedIn(tester);
      await tapText(tester, 'Hesabımı sil');
      await tapText(tester, 'Vazgeç');
      expect(cloud.deletedAccounts, isEmpty);

      await tapText(tester, 'Hesabımı sil');
      await tapText(tester, 'Kalıcı olarak sil');
      expect(cloud.deletedAccounts, hasLength(1));
      expect(state.isSignedIn, isFalse);
      expect(find.text('Hesabın silindi'), findsOneWidget);
      expect(find.byType(SettingsScreen), findsNothing);
    });

    signedInTest('a failed deletion says that the records are still here', (
      tester,
    ) async {
      await pumpSignedIn(tester);
      cloud.failWith = Exception('offline');
      await tapText(tester, 'Hesabımı sil');
      await tapText(tester, 'Kalıcı olarak sil');
      expect(find.textContaining('kayıtların duruyor'), findsOneWidget);
      expect(state.isSignedIn, isTrue);
      expect(find.text('Çıkış yap'), findsOneWidget);
    });

    signedInTest('the device wipe tells that account and backup stay', (
      tester,
    ) async {
      await pumpSignedIn(tester);
      await tapText(tester, 'Bu cihazdaki verileri sil');
      expect(find.textContaining('yedeğin silinmez'), findsOneWidget);
      await tapText(tester, 'Sil');
      expect(cloud.deletedAccounts, isEmpty);
    });

    signedInTest('dialogs and rows fit a narrow dark screen with large text', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(320, 640)
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      dark = true;
      addTearDown(() => dark = false);
      await pumpSignedIn(tester);
      cloud.failWith = Exception('offline');
      await tapText(tester, 'Hesabımı sil');
      await tapText(tester, 'Vazgeç');
      await tapText(tester, 'Çıkış yap');
      await tapText(tester, 'Çıkış yap');
      expect(find.text('Yine de çık'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('signed out there is no account to delete', (tester) async {
    await pumpSettings(tester);
    expect(find.text('Hesabımı sil'), findsNothing);
  });
}
