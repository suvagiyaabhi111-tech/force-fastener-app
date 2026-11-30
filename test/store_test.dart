import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:force_fastener/data/seed.dart';
import 'package:force_fastener/data/storage.dart';
import 'package:force_fastener/data/store.dart';
import 'package:force_fastener/logic/rates.dart';

import 'support/old_backup.dart';

void main() {
  final day = DateTime(2026, 12, 1, 10);

  test('a new phone starts with every price and three example customers', () async {
    final storage = MemoryStorage();
    final store = await AppStore.load(storage, clock: () => day);
    final book = store.book;
    expect(book.cats.map((c) => c.id), ['drywall', 'chipboard', 'ss', 'selftap']);
    expect(book.products.length, 116);
    expect(book.customers.length, 3);
    expect(book.settings.listDate, '2026-12-01');
    expect(book.appliedUpdate, Seed.instance.update!.id);
    expect(store.ui.updNotice, isNull);
    expect(storage.files.keys, containsAll([AppStore.dataFile, AppStore.uiFile]));
  });

  test('changes are kept on the phone', () async {
    final storage = MemoryStorage();
    final store = await AppStore.load(storage, clock: () => day);
    store.setSpecial('cust-ex1', 'regular', 'dw-6x13', 'nickel', 14000);
    store.setListPrice('dw-6x13', 'bill', 'black', 13300);
    store.setLang('gu');
    await store.flush();

    final again = await AppStore.load(storage, clock: () => day);
    final c = again.book.customerById('cust-ex1')!;
    expect(c.special['regular']!['dw-6x13|nickel'], 14000);
    expect(again.book.productById('dw-6x13')!.price['bill']!['black'], 13300);
    expect(again.ui.lang, 'gu');
    expect(again.book.settings.changedAt, day.millisecondsSinceEpoch);
  });

  test("the old app's backup restores, with the new prices", () async {
    final store = await AppStore.load(MemoryStorage(), clock: () => day);
    final backup = AppStore.readBackup(oldBackupJson)!;
    expect(backup.savedAt, DateTime.utc(2026, 11, 20, 9, 30).toLocal());
    expect(backup.book.customers.length, 2);

    store.restore(backup);
    final book = store.book;
    // Customers come across as they were.
    final patel = book.customerById('cust-a1')!;
    expect(patel.list, 'bill');
    expect(patel.disc.value, '5+2');
    expect(patel.special['bill']!['dw-6x25|black'], 17250);
    expect(book.customerById('cust-a2')!.disc.up, isTrue);
    expect(book.settings.contact, '98250 00000 · Rajkot');
    // Drywall and chipboard take the 1 Dec 2026 prices; S.S. and self tapping are added.
    final dw = book.productById('dw-6x25')!;
    expect(dw.price['regular']!['nickel'], 21700);
    expect(dw.price['bill']!['nickel'], 20500);
    expect(book.productById('cb-4x16')!.price['regular']!['zinc'], 19000);
    expect(book.catById('ss'), isNotNull);
    expect(book.productById('st-4x6.5'), isNotNull);
    expect(book.settings.listDate, '2026-12-01');
    expect(store.ui.updNotice, Seed.instance.update!.id);
    // Rates use them.
    expect(book.rateInfo(patel, dw, 'nickel', 'bill').rate, 19100); // 205 − 5% − 2% = 190.85 → ₹191
    expect(book.rateInfo(patel, dw, 'black', 'bill').rate, 17250);
  });

  test('a backup from this app restores in either app', () async {
    final store = await AppStore.load(MemoryStorage(), clock: () => day);
    store.setSpecial('cust-ex2', 'bill', 'ss-4x13', 'pan', 31050);
    final text = store.backupJson();
    final j = jsonDecode(text) as Map<String, dynamic>;
    expect(j['app'], 'force-fastener-rates');
    expect(j['kind'], 'backup');
    final data = j['data'] as Map<String, dynamic>;
    final c = (data['customers'] as List).firstWhere((e) => e['id'] == 'cust-ex2') as Map<String, dynamic>;
    expect((c['special'] as Map)['bill'], {'ss-4x13|pan': 310.5});
    final dw = (data['products'] as List).firstWhere((e) => e['id'] == 'dw-6x25') as Map<String, dynamic>;
    expect((dw['price'] as Map)['regular'], {'nickel': 217, 'black': 193, 'antique': 295});

    final other = await AppStore.load(MemoryStorage(), clock: () => day);
    other.removeExamples();
    other.restore(AppStore.readBackup(text)!);
    expect(other.book.customers.length, 3);
    expect(other.book.customerById('cust-ex2')!.special['bill']!['ss-4x13|pan'], 31050);
    expect(other.ui.updNotice, isNull);
  });

  test('files that are not backups are refused', () {
    expect(AppStore.readBackup('not json'), isNull);
    expect(AppStore.readBackup('{"app": "something-else"}'), isNull);
    expect(AppStore.readBackup('[1, 2]'), isNull);
  });

  test('saving prices drops special rates of deleted sizes and can set the date', () async {
    final store = await AppStore.load(MemoryStorage(), clock: () => DateTime(2026, 12, 5));
    final draft = store.book.copy();
    draft.products.removeWhere((p) => p.id == 'dw-6x25');
    store.savePrices(draft.products, draft.cats, newDate: true);
    expect(store.book.productById('dw-6x25'), isNull);
    expect(store.book.customerById('cust-ex1')!.special['regular'], isEmpty);
    expect(store.book.settings.listDate, '2026-12-05');
  });

  test('the backup reminder comes 3 days after unsaved changes', () async {
    var now = day;
    final store = await AppStore.load(MemoryStorage(), clock: () => now);
    expect(store.backupDue, isFalse);
    store.setRounding(500);
    now = day.add(const Duration(days: 4));
    expect(store.backupDue, isTrue);
    store.markBackedUp();
    expect(store.backupDue, isFalse);
  });

  test('deleting a customer clears them from the screens', () async {
    final store = await AppStore.load(MemoryStorage(), clock: () => day);
    store.pickRatesCustomer('cust-ex1');
    expect(store.ui.list, 'regular');
    store.pickShareCustomer('cust-ex1');
    store.deleteCustomer('cust-ex1');
    expect(store.ui.cust, isNull);
    expect(store.ui.share.cust, isNull);
  });
}
