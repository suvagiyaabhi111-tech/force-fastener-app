import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:force_fastener/data/seed.dart';
import 'package:force_fastener/data/ui_prefs.dart';
import 'package:force_fastener/l10n/app_localizations.dart';
import 'package:force_fastener/logic/format.dart';
import 'package:force_fastener/logic/labels.dart';
import 'package:force_fastener/logic/rates.dart';
import 'package:force_fastener/logic/search.dart';
import 'package:force_fastener/model/book.dart';

void main() {
  final en = lookupL10n(const Locale('en'));
  final gu = lookupL10n(const Locale('gu'));

  group('format', () {
    test('rupees from paise, grouped the Indian way', () {
      expect(fmtNum(14800), '148');
      expect(fmtNum(110500), '1,105');
      expect(fmtNum(12500000), '1,25,000');
      expect(fmtNum(13150), '131.50');
      expect(fmtRs(null), '—');
      expect(fmtRs(19000), '₹190');
      expect(fmtDec(2.5), '2.5');
      expect(fmtDec(18), '18');
      expect(fmtKg(0.735), '0.735');
      expect(paiseForInput(13150), '131.5');
      expect(paiseForInput(13105), '131.05');
      expect(paiseForInput(null), '');
    });

    test('sizes', () {
      expect(fmtSize('6x25'), '6×25');
      expect(normSize(' 6 × 25 '), '6x25');
      expect(normSize('6*25'), '6x25');
      expect(sizeParts('4x6.5'), ['4', '6.5']);
      expect(sizeParts('M6'), ['M6', '']);
    });

    test('numbers typed by a person', () {
      expect(parseNum(''), isNull);
      expect(parseNum('₹ 1,250'), 1250);
      expect(parseNum('-5'), -5);
      expect(parseNum('abc')!.isNaN, isTrue);
    });

    test('dates', () {
      final d = DateTime(2026, 12, 1);
      expect(fmtDate(d, 'en'), '1 Dec 2026');
      expect(fmtDate(d, 'en', long: true), '1 December 2026');
      expect(fmtDate(d, 'gu'), '1 ડિસેમ્બર, 2026');
      expect(isoDate(d), '2026-12-01');
      expect(parseIsoDate('2026-12-01'), d);
    });

    test('WhatsApp numbers get the India code', () {
      expect(waNumber('98250 00000'), '919825000000');
      expect(waNumber('09825000000'), '919825000000');
      expect(waNumber('+91 98250 00000'), '919825000000');
      expect(waNumber(''), '');
    });

    test('names sort the way people expect', () {
      final names = ['Shop 10', 'shop 2', 'Agarwal']..sort(compareNames);
      expect(names, ['Agarwal', 'shop 2', 'Shop 10']);
    });
  });

  group('discounts and margins', () {
    test('are read from what was typed', () {
      expect(parseDisc(Discount(value: '')), isNull);
      expect(parseDisc(Discount(value: '0')), isNull);
      final d = parseDisc(Discount(value: '5+2'))!;
      expect(d.error, isFalse);
      expect(d.factor, closeTo(0.95 * 0.98, 1e-12));
      expect(parseDisc(Discount(value: '100'))!.error, isTrue);
      expect(parseDisc(Discount(value: 'abc'))!.error, isTrue);
      expect(parseDisc(Discount(value: '150', up: true))!.error, isFalse);
      final a = parseDisc(Discount(type: 'amt', value: '₹ 5'))!;
      expect(a.isAmount, isTrue);
      expect(a.amount, 500);
      expect(parseDisc(Discount(type: 'amt', value: '-5'))!.error, isTrue);
    });

    test('have short labels in both languages', () {
      expect(discLabel(Discount(value: '5+2'), en), '5+2% off');
      expect(discLabel(Discount(value: '2.5'), en), '2.5% off');
      expect(discLabel(Discount(type: 'amt', value: '10', up: true), en), '₹10 more per box');
      expect(discLabel(Discount(), en), 'No discount');
      expect(discLabel(Discount(value: '5'), gu), '5% ઓછા');
    });
  });

  group('rates', () {
    late Book book;
    setUp(() => book = Seed.instance.newBook());
    Product p(String id) => book.productById(id)!;

    test('come from the list price, a discount, a margin or a special rate', () {
      final dw = p('dw-6x25');
      final list = dw.price['regular']!['nickel']!;
      expect(list, 21700);
      expect(book.rateInfo(null, dw, 'nickel', 'regular').rate, list);

      final c = Customer(
        id: 'c',
        name: 'C',
        list: 'regular',
        disc: Discount(value: '5'),
      );
      final ri = book.rateInfo(c, dw, 'nickel', 'regular');
      expect(ri.basis, Basis.pct);
      expect(ri.rate, 20600); // 217 − 5% = 206.15, rounded to ₹206

      c.disc = Discount(value: '10', up: true);
      expect(book.rateInfo(c, dw, 'nickel', 'regular').rate, 23900); // 217 + 10% = 238.70 → ₹239

      c.disc = Discount(type: 'amt', value: '5');
      expect(book.rateInfo(c, dw, 'nickel', 'regular').rate, 21200);

      c.special['regular'] = {'dw-6x25|nickel': 12345};
      final sp = book.rateInfo(c, dw, 'nickel', 'regular');
      expect(sp.basis, Basis.special);
      expect(sp.rate, 12345);
    });

    test('round to the step in Settings', () {
      book.settings.rounding = 500;
      expect(book.roundTo(14249), 14000);
      expect(book.roundTo(14250), 14500);
      book.settings.rounding = 1;
      expect(book.roundTo(14249.6), 14250);
      book.settings.rounding = 50;
      expect(book.roundTo(14024), 14000);
      expect(book.roundTo(14026), 14050);
    });

    test('use the Regular price when an item has no Bill price', () {
      final ss = p('ss-4x13');
      final ri = book.rateInfo(null, ss, 'csk', 'bill');
      expect(ri.fallback, isTrue);
      expect(ri.rate, ss.price['regular']!['csk']);
    });

    test('of the example customers', () {
      expect(book.rateInfo(book.customerById('cust-ex1'), p('dw-6x25'), 'black', 'regular').rate, 19000);
      expect(book.rateInfo(book.customerById('cust-ex2'), p('dw-6x25'), 'nickel', 'bill').rate, 20000);
    });

    test('add GST on top when the list says so', () {
      expect(book.gstOf(10000, 'regular'), isNull);
      book.lists.first.gst = 18;
      expect(book.gstOf(10000, 'regular'), 11800);
    });

    test('sizes are sorted by gauge, then length', () {
      final sizes = book.productsOf('selftap').map((x) => x.size).take(4).toList();
      expect(sizes, ['4x6.5', '4x9.5', '4x13', '4x16']);
    });
  });

  group('search', () {
    final book = Seed.instance.newBook();
    List<String> sizes(String q, String cat) => catView(book, book.catById(cat)!, parseQuery(q))?.prods.map((x) => x.size).toList() ?? [];
    List<String> columns(String q, String cat) =>
        catView(book, book.catById(cat)!, parseQuery(q))?.variants.map((v) => v.name).toList() ?? [];

    test('finds sizes however they are typed', () {
      expect(sizes('6x25', 'drywall'), ['6x25']);
      expect(sizes('6×25', 'drywall'), ['6x25']);
      expect(sizes('6 25', 'drywall'), ['6x25']);
      expect(sizes('625', 'drywall'), ['6x25']);
      expect(sizes('50', 'drywall'), ['6x50', '8x50']);
      expect(sizes('6.5', 'selftap'), ['4x6.5', '6x6.5']);
      expect(sizes('8x', 'drywall').length, 7);
    });

    test('words pick categories and columns', () {
      expect(columns('black', 'drywall'), ['Black']);
      expect(catView(book, book.catById('chipboard')!, parseQuery('black')), isNull);
      expect(columns('ss pan', 'ss'), ['PAN']);
      expect(catView(book, book.catById('selftap')!, parseQuery('ss pan')), isNull);
      expect(columns('s.s.', 'ss'), ['CSK', 'PAN']);
    });
  });

  group('messages', () {
    final book = Seed.instance.newBook();

    test('the price list as a WhatsApp message', () {
      final msg = buildMessage(book, ShareOptions(), en).split('\n');
      expect(msg[0], '*FORCE FASTENER* · Price list');
      expect(msg[1], 'Rates as of 1 Dec 2026');
      expect(msg[2], 'Rates in ₹ per box');
      expect(msg[4], '*Drywall Screw* (Nickel / Black / Antique)');
      expect(msg[5], '6×13 · 1000 pcs: ₹153 / ₹138 / ₹200');
      expect(msg, contains('*Chipboard Screw*'));
    });

    test('for a customer, chosen sizes only, in Gujarati', () {
      final o = ShareOptions(
        cust: 'cust-ex1',
        mode: 'pick',
        offCats: {'chipboard', 'ss', 'selftap'},
        offVars: {
          'drywall': {'nickel', 'antique'},
        },
      );
      o.offSizes.addAll(book.productsOf('drywall').where((x) => x.size != '6x25').map((x) => x.id));
      final msg = buildMessage(book, o, gu).split('\n');
      expect(msg[1], 'Example – Dealer માટે');
      expect(msg.last, '6×25 · 1000 નંગ: ₹190');
    });

    test('one rate', () {
      final cat = book.catById('drywall')!;
      final text = rateMessage(book, book.customerById('cust-ex1'), book.productById('dw-6x25')!, cat, cat.variants[1], 'regular', en);
      expect(text, 'Force Fastener\nDrywall Screw 6×25 Black\n₹190 per box (1000 pcs)\nRates as of 1 Dec 2026');
    });

    test('file names', () {
      expect(fileBase(book, ShareOptions(cust: 'cust-ex1')), 'Force-Fastener-price-list-Example-Dealer-2026-12-01');
      expect(fileBase(book, ShareOptions(list: 'bill')), 'Force-Fastener-price-list-Bill-2026-12-01');
    });
  });
}
