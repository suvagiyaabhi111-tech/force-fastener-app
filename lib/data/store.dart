import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../logic/format.dart';
import '../logic/rates.dart';
import '../model/book.dart';
import 'seed.dart';
import 'storage.dart';
import 'ui_prefs.dart';

/// A backup file, read and checked.
class Backup {
  const Backup(this.book, this.savedAt);

  final Book book;

  /// When it was saved; null when the file doesn't say.
  final DateTime? savedAt;
}

/// The app's data and screen settings. Screens read from it and change things only through
/// its methods, which save to the phone and tell the screens to redraw.
class AppStore extends ChangeNotifier {
  AppStore._(this.storage, this.book, this.ui, this.clock);

  static const dataFile = 'force-fastener-data.json';
  static const uiFile = 'force-fastener-ui.json';

  final Storage storage;
  final DateTime Function() clock;
  Book book;
  UiPrefs ui;

  /// False after saving to the phone failed.
  bool saveOk = true;

  Future<void> _writes = Future.value();

  /// Loads the data from the phone, or starts with the prices that come with the app.
  static Future<AppStore> load(Storage storage, {DateTime Function()? clock}) async {
    final seed = Seed.instance;
    Book? saved;
    try {
      final text = await storage.read(dataFile);
      if (text != null) saved = Book.tryFromJson(jsonDecode(text), defaultDate: seed.date);
    } catch (_) {
      saved = null;
    }
    final book = saved ?? seed.newBook();
    final updated = saved != null && seed.upgrade(book);
    var ui = UiPrefs();
    try {
      final text = await storage.read(uiFile);
      if (text != null) ui = UiPrefs.fromJson(jsonDecode(text));
    } catch (_) {
      ui = UiPrefs();
    }
    final store = AppStore._(storage, book, ui, clock ?? DateTime.now);
    store._fixUi();
    if (updated) store.ui.updNotice = seed.update?.id;
    store._saveData();
    store._saveUi();
    await store.flush();
    return store;
  }

  int get _now => clock().millisecondsSinceEpoch;

  /// Waits until everything is written to the phone.
  Future<void> flush() => _writes;

  void _write(String name, String text) {
    _writes = _writes.then((_) async {
      try {
        await storage.write(name, text);
        if (!saveOk) {
          saveOk = true;
          notifyListeners();
        }
      } catch (_) {
        if (saveOk) {
          saveOk = false;
          notifyListeners();
        }
      }
    });
  }

  void _saveData() => _write(dataFile, jsonEncode(book.toJson()));
  void _saveUi() => _write(uiFile, jsonEncode(ui.toJson()));

  /// Data changed by the person: saved, and counted for the backup reminder.
  void _commit() {
    book.settings.changedAt = _now;
    _saveData();
    notifyListeners();
  }

  void _uiChanged() {
    _saveUi();
    notifyListeners();
  }

  void _fixUi() {
    if (!book.hasList(ui.list)) ui.list = book.lists.first.id;
    if (book.customerById(ui.cust) == null) ui.cust = null;
    if (ui.cat != 'all' && book.catById(ui.cat) == null) ui.cat = 'all';
    final sh = ui.share;
    if (!book.hasList(sh.list)) sh.list = book.lists.first.id;
    if (book.customerById(sh.cust) == null) sh.cust = null;
  }

  // ---------------- screen settings ----------------

  void setLang(String lang) {
    ui.lang = lang == 'gu' ? 'gu' : 'en';
    _uiChanged();
  }

  void setTab(String tab) {
    if (ui.tab == tab) return;
    ui.tab = tab;
    _uiChanged();
  }

  /// Picks the customer whose rates the Rates tab shows; null for list prices.
  void pickRatesCustomer(String? id) {
    ui.cust = id;
    final c = book.customerById(id);
    if (c != null) {
      ui.list = c.list;
      c.lastUsed = _now;
      _saveData();
    }
    _uiChanged();
  }

  void setRatesList(String listId) {
    ui.list = listId;
    _uiChanged();
  }

  void setRatesCat(String cat) {
    ui.cat = cat;
    _uiChanged();
  }

  void dismissUpdate() {
    ui.updNotice = null;
    _uiChanged();
  }

  /// Changes the Price list tab options.
  void updateShare(void Function(ShareOptions o) change) {
    change(ui.share);
    _uiChanged();
  }

  void pickShareCustomer(String? id) {
    ui.share.cust = id;
    final c = book.customerById(id);
    if (c != null) {
      ui.share.list = c.list;
      c.lastUsed = _now;
      _saveData();
    }
    _uiChanged();
  }

  // ---------------- prices and rates ----------------

  /// Sets or removes (null) a customer's special rate for one item.
  void setSpecial(String customerId, String listId, String productId, String variantId, int? paise) {
    final c = book.customerById(customerId);
    if (c == null) return;
    final row = c.special.putIfAbsent(listId, () => {});
    if (paise == null) {
      row.remove(keyOf(productId, variantId));
    } else {
      row[keyOf(productId, variantId)] = paise;
    }
    _commit();
  }

  /// Sets or removes (null) one list price.
  void setListPrice(String productId, String listId, String variantId, int? paise) {
    final p = book.productById(productId);
    if (p == null) return;
    final row = p.price.putIfAbsent(listId, () => {});
    if (paise == null) {
      row.remove(variantId);
    } else {
      row[variantId] = paise;
    }
    _commit();
  }

  /// Saves the price editor's work: all sizes and categories at once.
  void savePrices(List<Product> products, List<ProductCategory> cats, {required bool newDate}) {
    book.products = products;
    book.cats = cats;
    // Special rates of deleted sizes or types go too.
    final valid = <String>{};
    for (final p in products) {
      final cat = book.catById(p.cat);
      if (cat == null) continue;
      for (final v in cat.variants) {
        valid.add(keyOf(p.id, v.id));
      }
    }
    for (final c in book.customers) {
      for (final row in c.special.values) {
        row.removeWhere((key, _) => !valid.contains(key));
      }
    }
    if (newDate) book.settings.listDate = isoDate(clock());
    _fixUi();
    _commit();
  }

  // ---------------- customers ----------------

  String newId(String prefix) {
    final r = Random();
    final tail = List.generate(4, (_) => '0123456789abcdefghijklmnopqrstuvwxyz'[r.nextInt(36)]).join();
    return '$prefix-${_now.toRadixString(36)}$tail';
  }

  void saveCustomer(Customer draft) {
    draft.name = draft.name.trim();
    draft.disc.value = draft.disc.value.trim();
    draft.example = false;
    final i = book.customers.indexWhere((c) => c.id == draft.id);
    if (i >= 0) {
      book.customers[i] = draft.copy();
    } else {
      book.customers.add(draft.copy());
    }
    _commit();
  }

  void deleteCustomer(String id) {
    book.customers.removeWhere((c) => c.id == id);
    _fixUi();
    _saveUi();
    _commit();
  }

  void removeExamples() {
    book.customers.removeWhere((c) => c.example);
    _fixUi();
    _saveUi();
    _commit();
  }

  // ---------------- settings ----------------

  void setRounding(int paise) {
    book.settings.rounding = paise;
    _commit();
  }

  void setListDate(DateTime d) {
    book.settings.listDate = isoDate(d);
    _commit();
  }

  void setBusiness({String? bizName, String? contact, String? footer}) {
    final s = book.settings;
    if (bizName != null) s.bizName = bizName.trim().isEmpty ? 'Force Fastener' : bizName.trim();
    if (contact != null) s.contact = contact.trim();
    if (footer != null) s.footer = footer.trim();
    _commit();
  }

  void renameList(String id, String name) {
    if (name.trim().isEmpty) return;
    book.listById(id).name = name.trim();
    _commit();
  }

  void setListGst(String id, double gst) {
    book.listById(id).gst = gst;
    _commit();
  }

  // ---------------- backup ----------------

  /// True when there are changes and the last backup is more than 3 days old.
  bool get backupDue {
    final s = book.settings;
    if (s.changedAt == 0 || s.changedAt <= s.lastBackup) return false;
    return _now - (s.lastBackup == 0 ? s.changedAt : s.lastBackup) > 3 * 86400000;
  }

  String backupFileName() => 'force-fastener-rates-backup-${isoDate(clock())}.json';

  /// The backup file, in the same form as the old app's, so either app can restore it.
  String backupJson() {
    final data = book.toJson();
    (data['settings'] as Map<String, dynamic>)['lastBackup'] = _now;
    return jsonEncode({'app': Book.appId, 'kind': 'backup', 'v': 1, 'savedAt': clock().toUtc().toIso8601String(), 'data': data});
  }

  void markBackedUp() {
    book.settings.lastBackup = _now;
    _saveData();
    notifyListeners();
  }

  /// Reads a backup file; null when it isn't a Force Fastener backup.
  static Backup? readBackup(String text) {
    dynamic obj;
    try {
      obj = jsonDecode(text);
    } catch (_) {
      return null;
    }
    final data = obj is Map && obj['data'] is Map ? obj['data'] : obj;
    final book = Book.tryFromJson(data, defaultDate: Seed.instance.date);
    if (book == null) return null;
    final saved = obj is Map && obj['savedAt'] is String ? DateTime.tryParse(obj['savedAt'] as String)?.toLocal() : null;
    return Backup(book, saved);
  }

  /// Replaces everything with a backup.
  void restore(Backup backup) {
    final b = backup.book;
    final updated = Seed.instance.upgrade(b);
    b.settings.lastBackup = _now;
    book = b;
    ui.cust = null;
    ui.share.cust = null;
    ui.cat = 'all';
    ui.updNotice = updated ? Seed.instance.update?.id : null;
    _fixUi();
    _saveData();
    _uiChanged();
  }
}
