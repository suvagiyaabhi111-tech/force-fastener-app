import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:force_fastener/data/seed.dart';
import 'package:force_fastener/data/ui_prefs.dart';
import 'package:force_fastener/logic/labels.dart';
import 'package:force_fastener/pricelist/export.dart';
import 'package:force_fastener/pricelist/layout.dart';
import 'package:force_fastener/pricelist/painter.dart';
import 'package:force_fastener/pricelist/pdf.dart';

void main() {
  final book = Seed.instance.newBook();

  group('page layout', () {
    test('every size is on a page once, inside the margins, in order', () {
      final views = shareSelection(book, ShareOptions());
      final lay = layoutPriceList(views);
      expect(lay.pages, isNotEmpty);
      final placed = <String>[];
      for (final page in lay.pages) {
        for (final b in page.blocks) {
          expect(b.items.first.isGap, isFalse);
          expect(b.items.last.isGap, isFalse);
          expect(b.y + lay.metrics.title + lay.metrics.head + b.h, lessThanOrEqualTo(pageH - pageMargin - 120 + 0.001));
          expect(b.x, greaterThanOrEqualTo(pageMargin));
          expect(b.x + b.w, lessThanOrEqualTo(pageW - pageMargin + 0.001));
          placed.addAll(b.items.where((i) => !i.isGap).map((i) => i.product!.id));
        }
      }
      final all = [for (final v in views) ...v.prods.map((p) => p.id)];
      expect(placed, all);
    });

    test('a table splits only between gauge groups', () {
      final views = shareSelection(book, ShareOptions());
      final lay = layoutPriceList(views);
      for (final page in lay.pages) {
        for (final b in page.blocks) {
          final view = b.view;
          final rows = b.items.where((i) => !i.isGap).map((i) => i.product!).toList();
          final last = rows.last;
          final i = view.prods.indexOf(last);
          if (i + 1 < view.prods.length) {
            // The next size of this table starts a new gauge group.
            expect(view.prods[i + 1].size.split('x').first, isNot(last.size.split('x').first));
          }
        }
      }
    });

    test('a single short table sits in the middle of the first page', () {
      final o = ShareOptions(mode: 'pick', offCats: {'drywall', 'ss', 'selftap'});
      final lay = layoutPriceList(shareSelection(book, o));
      expect(lay.pages.length, 1);
      final b = lay.pages.single.blocks.single;
      expect(b.x + b.w / 2, closeTo(pageW / 2, 0.001));
    });
  });

  group('PDF file', () {
    test('has a page for each picture and a correct index', () {
      final bytes = buildPdf([
        PdfPicture(2, 2, rgbaToRgb([255, 0, 0, 255, 0, 255, 0, 255, 0, 0, 255, 255, 255, 255, 255, 255])),
        PdfPicture(1, 1, rgbaToRgb([1, 2, 3, 255])),
      ], title: 'Force-Fastener-price-list');
      final text = latin1.decode(bytes);
      expect(text.startsWith('%PDF-1.4'), isTrue);
      expect(text, contains('/Count 2'));
      expect(text.trimRight().endsWith('%%EOF'), isTrue);
      final xrefAt = int.parse(RegExp(r'startxref\n(\d+)').firstMatch(text)!.group(1)!);
      expect(text.substring(xrefAt, xrefAt + 4), 'xref');
      final entries = RegExp(r'(\d{10}) 00000 n ').allMatches(text.substring(xrefAt)).map((m) => int.parse(m.group(1)!)).toList();
      expect(entries.length, 9);
      for (var id = 1; id <= entries.length; id++) {
        expect(text.substring(entries[id - 1]).startsWith('$id 0 obj'), isTrue, reason: 'object $id');
      }
    });

    test('RGBA pictures become RGB', () {
      expect(rgbaToRgb([1, 2, 3, 4, 5, 6, 7, 8]), [1, 2, 3, 5, 6, 7]);
    });
  });

  testWidgets('the price list is made as a PDF and as pictures', (tester) async {
    final doc = PriceListDoc(book, ShareOptions(cust: 'cust-ex1', lang: 'gu'));
    expect(doc.pages, isNotEmpty);
    final pdf = await tester.runAsync(() => exportPriceList(doc, pdf: true, baseName: 'list'));
    expect(pdf!.single.name, 'list.pdf');
    expect(latin1.decode(pdf.single.bytes.sublist(0, 8)), '%PDF-1.4');
    final png = await tester.runAsync(() => exportPriceList(doc, pdf: false, baseName: 'list'));
    expect(png!.length, doc.pages.length);
    expect(png.first.bytes.sublist(1, 4), [0x50, 0x4E, 0x47]);
  });
}
