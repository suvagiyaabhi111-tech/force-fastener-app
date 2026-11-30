import 'dart:convert';

import '../model/book.dart';
import 'seed_data.dart';

/// A new price list that comes with the app. Phones with older prices take it once.
class PriceUpdate {
  const PriceUpdate({required this.id, required this.date, required this.cats});

  final String id;

  /// Date of the price list, "2026-12-01".
  final String date;

  /// Categories whose list prices it replaces.
  final List<String> cats;
}

/// The screw types, sizes and prices that come with the app.
class Seed {
  Seed._(this.date, this.update, this._json);

  factory Seed.load() {
    final j = jsonDecode(seedJson.replaceAll('\n', '')) as Map<String, dynamic>;
    final u = j['update'];
    final update = u is Map ? PriceUpdate(id: '${u['id']}', date: '${u['date']}', cats: [for (final c in u['cats'] as List) '$c']) : null;
    return Seed._('${j['date']}', update, j);
  }

  static final Seed instance = Seed.load();

  /// Date of the prices that come with the app.
  final String date;
  final PriceUpdate? update;
  final Map<String, dynamic> _json;

  /// Fresh copies, so the app can change them.
  List<ProductCategory> get cats => [for (final c in _json['cats'] as List) ProductCategory.fromJson(Map<String, dynamic>.from(c as Map))];

  List<Product> get products => [for (final p in _json['products'] as List) Product.fromJson(Map<String, dynamic>.from(p as Map))];

  /// The data of a new phone: all prices, two lists and three example customers.
  Book newBook() {
    final cats = this.cats;
    return Book(
      settings: Settings(listDate: date),
      lists: [
        PriceList(id: 'regular', name: 'Regular'),
        PriceList(id: 'bill', name: 'Bill'),
      ],
      cats: cats,
      products: products,
      seeded: [for (final c in cats) c.id],
      appliedUpdate: update?.id,
      customers: [
        Customer(
          id: 'cust-ex1',
          name: 'Example – Dealer',
          list: 'regular',
          disc: Discount(type: 'pct', value: '5'),
          special: {
            'regular': {'dw-6x25|black': 19000},
          },
          example: true,
        ),
        Customer(
          id: 'cust-ex2',
          name: 'Example – Bill customer',
          list: 'bill',
          disc: Discount(type: 'amt', value: '5'),
          example: true,
        ),
        Customer(
          id: 'cust-ex3',
          name: 'Example – Retail +10%',
          list: 'regular',
          disc: Discount(type: 'pct', value: '10', up: true),
          example: true,
        ),
      ],
    );
  }

  /// Brings data from an older version (or an old backup) up to date. Returns true when
  /// a new price list was applied, so the app can say so once.
  bool upgrade(Book d) {
    for (final l in d.lists) {
      if (!l.gst.isFinite || l.gst < 0) l.gst = 0;
    }
    final firstList = d.lists.first.id;
    for (final c in d.customers) {
      if (!d.hasList(c.list)) c.list = firstList;
    }

    // New screw types reach phones that already have data, once; a category deleted later is not brought back.
    if (d.seeded.isEmpty) d.seeded = ['drywall', 'chipboard'];
    final seedProducts = products;
    for (final sc in cats) {
      if (d.seeded.contains(sc.id)) continue;
      d.seeded.add(sc.id);
      if (d.catById(sc.id) != null) continue;
      d.cats.add(sc);
      for (final p in seedProducts) {
        if (p.cat == sc.id && d.productById(p.id) == null) d.products.add(p);
      }
    }

    // A new price list replaces those categories' list prices once.
    // Customers, discounts, special rates and other categories stay as they are.
    final u = update;
    if (u == null || d.appliedUpdate == u.id) return false;
    var changed = 0;
    for (final sp in seedProducts) {
      if (!u.cats.contains(sp.cat)) continue;
      final p = d.productById(sp.id);
      if (p == null) continue;
      for (final e in sp.price.entries) {
        p.price.putIfAbsent(e.key, () => {}).addAll(e.value);
      }
      if (sp.pcs != null) p.pcs = sp.pcs;
      if (sp.kg != null) p.kg = sp.kg;
      changed++;
    }
    d.settings.listDate = u.date;
    d.appliedUpdate = u.id;
    return changed > 0;
  }
}
