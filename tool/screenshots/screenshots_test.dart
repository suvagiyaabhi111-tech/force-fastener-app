// Renders the main screens and a price list page with the real fonts, for checking the design.
// Not part of the normal test run. From the repository root:
//   flutter test tool/screenshots/screenshots_test.dart --update-goldens
// The pictures (and a sample PDF) land in tool/screenshots/shots/ (ignored by git).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:force_fastener/app.dart';
import 'package:force_fastener/data/storage.dart';
import 'package:force_fastener/data/store.dart';
import 'package:force_fastener/pricelist/export.dart';
import 'package:force_fastener/pricelist/painter.dart';
import 'package:force_fastener/ui/customer_editor.dart';
import 'package:force_fastener/ui/home.dart';
import 'package:force_fastener/ui/price_editor.dart';
import 'package:force_fastener/ui/rate_sheet.dart';

import '../../test/support/fake_device.dart';

Future<void> _loadFonts() async {
  final mont = FontLoader('Montserrat');
  for (final w in ['Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    mont.addFont(rootBundle.load('assets/fonts/Montserrat-$w.ttf'));
  }
  await mont.load();
  final guj = FontLoader('NotoSansGujarati');
  for (final w in ['Regular', 'SemiBold', 'Bold', 'ExtraBold']) {
    guj.addFont(rootBundle.load('assets/fonts/NotoSansGujarati-$w.ttf'));
  }
  await guj.load();
  // Roboto (the phone's font) and the Material icons come with Flutter.
  final dir = Directory('${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts');
  final roboto = FontLoader('Roboto');
  for (final f in dir.listSync().whereType<File>()) {
    final name = f.uri.pathSegments.last;
    final bytes = f.readAsBytesSync();
    if (name.startsWith('MaterialIcons')) await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
    if (RegExp(r'^Roboto-(Regular|Medium|Bold)\.ttf$').hasMatch(name)) roboto.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await roboto.load();
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('screens', (tester) async {
    tester.view.physicalSize = const Size(390, 844) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final store = await AppStore.load(MemoryStorage(), clock: () => DateTime(2026, 12, 1, 10));
    await tester.pumpWidget(ForceFastenerApp(store: store, device: FakeDevice(), themeMode: ThemeMode.light));
    final home = find.byType(HomeScreen, skipOffstage: false);
    await tester.runAsync(() => precacheImage(const AssetImage('assets/images/mark.png'), tester.element(home)));
    await tester.runAsync(loadMark);
    await tester.pumpAndSettle();
    var n = 0;
    Future<void> shot(String name) async {
      await tester.pumpAndSettle();
      n++;
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/${n.toString().padLeft(2, '0')}-$name.png'));
    }

    await shot('rates-list-price');
    store.pickRatesCustomer('cust-ex1');
    await shot('rates-dealer');
    final dw = store.book.catById('drywall')!;
    openRateSheet(tester.element(home), store.book.productById('dw-6x25')!, dw, dw.variants[1]);
    await shot('rate-sheet');
    Navigator.of(tester.element(home)).pop();
    store.setLang('gu');
    await shot('rates-gujarati');
    store.setLang('en');
    store.setTab('customers');
    await shot('customers');
    openCustomerEditor(tester.element(home), id: 'cust-ex1');
    await shot('customer-editor');
    Navigator.of(tester.element(home)).pop();
    store.setTab('share');
    await shot('price-list-tab');
    store.setTab('settings');
    await shot('settings');
    openPriceEditor(tester.element(home));
    await shot('price-editor');
    Navigator.of(tester.element(home)).pop();
    await tester.pumpAndSettle();

    // A whole price list, as the customer gets it.
    final mark = await tester.runAsync(loadMark);
    final doc = PriceListDoc(store.book, store.ui.share, mark: mark);
    await tester.runAsync(() async {
      final pdf = await exportPriceList(doc, pdf: true, baseName: 'price-list');
      File('tool/screenshots/shots/price-list.pdf').writeAsBytesSync(pdf.single.bytes);
      final pngs = await exportPriceList(doc, pdf: false, baseName: 'page');
      for (final f in pngs) {
        File('tool/screenshots/shots/${f.name}').writeAsBytesSync(f.bytes);
      }
    });
  });
}
