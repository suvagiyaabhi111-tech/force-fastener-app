import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:force_fastener/app.dart';
import 'package:force_fastener/data/storage.dart';
import 'package:force_fastener/data/store.dart';
import 'package:force_fastener/l10n/app_localizations.dart';
import 'package:force_fastener/ui/customer_editor.dart';
import 'package:force_fastener/ui/customer_picker.dart';
import 'package:force_fastener/ui/home.dart';
import 'package:force_fastener/ui/price_editor.dart';
import 'package:force_fastener/ui/rate_sheet.dart';

import 'support/fake_device.dart';
import 'support/old_backup.dart';

Future<(AppStore, FakeDevice)> pumpApp(WidgetTester tester, {String lang = 'en', double textScale = 1.3}) async {
  tester.view.physicalSize = const Size(360, 690) * 3;
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final store = await AppStore.load(MemoryStorage(), clock: () => DateTime(2026, 12, 1, 10));
  store.setLang(lang);
  final device = FakeDevice();
  await tester.pumpWidget(ForceFastenerApp(store: store, device: device, themeMode: ThemeMode.light));
  await tester.pumpAndSettle();
  return (store, device);
}

BuildContext homeContext(WidgetTester tester) => tester.element(find.byType(HomeScreen, skipOffstage: false));

/// Scrolls the top sheet or screen to a text, then taps it.
Future<void> tapText(WidgetTester tester, String text) async {
  // The page itself scrolls down; text boxes have sideways scrollers of their own.
  final page = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last;
  // Rows kept just outside the view count as offstage, so look at the whole page.
  final finder = find.descendant(of: page, matching: find.textContaining(text, skipOffstage: false));
  await tester.drag(page, const Offset(0, 5000));
  await tester.pumpAndSettle();
  for (var i = 0; i < 50 && finder.evaluate().isEmpty; i++) {
    await tester.drag(page, const Offset(0, -200));
    await tester.pump();
  }
  if (finder.evaluate().isEmpty) {
    final shown = find.byType(Text).evaluate().map((e) => (e.widget as Text).data ?? (e.widget as Text).textSpan?.toPlainText());
    fail('No "$text" on screen. Texts: ${shown.take(30).join(' | ')}');
  }
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

Future<void> closeTop(WidgetTester tester) async {
  Navigator.of(homeContext(tester)).pop();
  await tester.pumpAndSettle();
}

void main() {
  // Every screen and sheet on a 360 dp phone with large text, in both languages.
  // A layout that doesn't fit fails the test with an overflow error.
  for (final lang in ['en', 'gu']) {
    testWidgets('every screen fits a narrow phone ($lang)', (tester) async {
      final (store, _) = await pumpApp(tester, lang: lang);
      final t = lookupL10n(Locale(lang));
      final book = store.book;

      store.pickRatesCustomer('cust-ex1');
      store.setRatesList('bill');
      await tester.pumpAndSettle();
      for (final tab in ['customers', 'share', 'settings', 'rates']) {
        store.setTab(tab);
        await tester.pumpAndSettle();
      }
      store.setTab('share');
      store.updateShare((o) => o.mode = 'pick');
      await tester.pumpAndSettle();
      store.updateShare((o) => o.fmt = 'text');
      await tester.pumpAndSettle();
      store.setTab('rates');
      await tester.pumpAndSettle();

      final dw = book.catById('drywall')!;
      openRateSheet(homeContext(tester), book.productById('dw-6x25')!, dw, dw.variants[1]);
      await tester.pumpAndSettle();
      await tapText(tester, t.changeListPrice);
      await closeTop(tester);

      openCustomerPicker(homeContext(tester), current: null, onPick: (_) {});
      await tester.pumpAndSettle();
      await closeTop(tester);

      openCustomerEditor(homeContext(tester), id: 'cust-ex1');
      await tester.pumpAndSettle();
      await tapText(tester, t.spAdd);
      await closeTop(tester);
      openCustomerEditor(homeContext(tester));
      await tester.pumpAndSettle();
      await closeTop(tester);

      openPriceEditor(homeContext(tester));
      await tester.pumpAndSettle();
      await tapText(tester, t.peBulk);
      expect(find.byType(BottomSheet), findsOneWidget);
      await closeTop(tester);
      await tapText(tester, '6×13');
      expect(find.byType(BottomSheet), findsOneWidget);
      await closeTop(tester);
      await tapText(tester, t.peEditCat);
      expect(find.byType(BottomSheet), findsOneWidget);
      await closeTop(tester);
      await closeTop(tester);
    });
  }

  testWidgets('picking a customer shows their rates, special rates in gold', (tester) async {
    final semantics = tester.ensureSemantics();
    final (store, _) = await pumpApp(tester, textScale: 1);
    await tester.tap(find.text('List price'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Example – Dealer'));
    await tester.pumpAndSettle();
    expect(store.ui.cust, 'cust-ex1');
    expect(find.bySemanticsLabel('Drywall Screw 6×25 Black: ₹190'), findsOneWidget);
    expect(find.bySemanticsLabel('Drywall Screw 6×25 Nickel: ₹206'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a special rate is saved from the rate sheet', (tester) async {
    final semantics = tester.ensureSemantics();
    final (store, device) = await pumpApp(tester, textScale: 1);
    store.pickRatesCustomer('cust-ex3');
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Drywall Screw 6×13 Nickel: ₹168'));
    await tester.pumpAndSettle();
    final sheet = find.byType(BottomSheet);
    await tester.enterText(find.descendant(of: sheet, matching: find.byType(TextField)).first, '160');
    await tester.tap(find.descendant(of: sheet, matching: find.text('Save')));
    await tester.pumpAndSettle();
    expect(store.book.customerById('cust-ex3')!.special['regular']!['dw-6x13|nickel'], 16000);
    await tester.tap(find.descendant(of: sheet, matching: find.textContaining('WhatsApp')));
    await tester.pumpAndSettle();
    expect(device.urls.single, startsWith('https://wa.me/?text=Force%20Fastener'));
    semantics.dispose();
  });

  testWidgets('a new customer with a discount', (tester) async {
    final (store, _) = await pumpApp(tester, textScale: 1);
    openCustomerEditor(homeContext(tester));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Patel Hardware');
    await tester.enterText(find.byType(TextField).at(3), '5+2');
    await tester.pumpAndSettle();
    expect(find.textContaining('→'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final c = store.book.customers.firstWhere((c) => c.name == 'Patel Hardware');
    expect(c.disc.value, '5+2');
    expect(find.byType(CustomerEditor), findsNothing);
  });

  testWidgets('the price editor saves a new price and the date', (tester) async {
    final (store, _) = await pumpApp(tester, textScale: 1);
    openPriceEditor(homeContext(tester));
    await tester.pumpAndSettle();
    // The boxes of the first row: pieces, then Nickel, Black, Antique.
    await tester.enterText(find.byType(TextField).at(1), '160');
    await tester.pumpAndSettle();
    expect(find.text('1 change'), findsOneWidget);
    await tester.tap(find.text('Save prices'));
    await tester.pumpAndSettle();
    expect(store.book.productById('dw-6x13')!.price['regular']!['nickel'], 16000);
    expect(store.book.settings.listDate, '2026-12-01');
  });

  testWidgets("the old app's backup restores from Settings", (tester) async {
    final (store, device) = await pumpApp(tester, textScale: 1);
    store.setTab('settings');
    await tester.pumpAndSettle();
    device.nextPick = utf8.encode(oldBackupJson);
    await tapText(tester, 'Restore from backup');
    await tester.tap(find.text('Replace with backup'));
    await tester.pumpAndSettle();
    expect(store.book.customerById('cust-a1')!.name, 'Patel Hardware');
    expect(store.book.productById('dw-6x25')!.price['regular']!['nickel'], 21700);
  });
}
