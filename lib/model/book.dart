// Everything the app keeps: price lists, screw categories with their sizes and prices,
// customers with their discounts and special rates, and settings.
//
// The JSON form is the same as the old Force Fastener app's backup file, so a backup
// from either app restores in the other. In JSON, prices are rupees; in the app they
// are int paise.

/// One price list, like Regular or Bill.
class PriceList {
  PriceList({required this.id, required this.name, this.gst = 0});

  final String id;
  String name;

  /// GST on top, in percent. 0 means the rates already include it.
  double gst;

  factory PriceList.fromJson(Map<String, dynamic> j) =>
      PriceList(id: _str(j['id']), name: _str(j['name'], 'List'), gst: _double(j['gst']) ?? 0);

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'gst': _num(gst)};
}

/// One column of a category: a finish (Nickel, Black) or a head (CSK, PAN).
class Variant {
  Variant({required this.id, required this.name});

  final String id;
  String name;

  factory Variant.fromJson(Map<String, dynamic> j) => Variant(id: _str(j['id']), name: _str(j['name']));

  Map<String, dynamic> toJson() => {'id': id, 'name': name};
}

/// A kind of screw, like Drywall Screw, with its columns.
class ProductCategory {
  ProductCategory({required this.id, required this.name, required this.variants});

  final String id;
  String name;
  List<Variant> variants;

  factory ProductCategory.fromJson(Map<String, dynamic> j) =>
      ProductCategory(id: _str(j['id']), name: _str(j['name']), variants: _list(j['variants']).map(Variant.fromJson).toList());

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'variants': variants.map((v) => v.toJson()).toList()};

  Variant? variant(String id) {
    for (final v in variants) {
      if (v.id == id) return v;
    }
    return null;
  }
}

/// One size of a category, with its box and its list prices.
class Product {
  Product({required this.id, required this.cat, required this.size, this.pcs, this.kg, Map<String, Map<String, int>>? price})
    : price = price ?? {};

  final String id;
  String cat;
  String size;

  /// Pieces per box.
  int? pcs;

  /// Weight per box in kg.
  double? kg;

  /// Price per box in paise: price[listId][variantId].
  Map<String, Map<String, int>> price;

  factory Product.fromJson(Map<String, dynamic> j) => Product(
    id: _str(j['id']),
    cat: _str(j['cat']),
    size: _str(j['size']),
    pcs: _double(j['pcs'])?.round(),
    kg: _positive(_double(j['kg'])),
    price: _moneyTable(j['price']),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'cat': cat,
    'size': size,
    'pcs': pcs,
    'kg': kg == null ? null : _num(kg!),
    'price': _moneyTableJson(price),
  };
}

/// How a customer's rate differs from the list price.
class Discount {
  Discount({this.type = 'pct', this.value = '', this.up = false});

  /// 'pct' for percent, 'amt' for rupees per box.
  String type;

  /// What was typed: "5", "5+2", "10".
  String value;

  /// True for a margin (added on top), false for a discount (taken off).
  bool up;

  bool get isAmount => type == 'amt';

  factory Discount.fromJson(dynamic j) {
    if (j is! Map) return Discount();
    final v = j['value'];
    return Discount(type: j['type'] == 'amt' ? 'amt' : 'pct', value: v == null ? '' : '$v', up: j['dir'] == 'up');
  }

  Map<String, dynamic> toJson() => {'type': type, 'value': value, 'dir': up ? 'up' : 'down'};

  Discount copy() => Discount(type: type, value: value, up: up);
}

class Customer {
  Customer({
    required this.id,
    required this.name,
    this.phone = '',
    this.note = '',
    required this.list,
    Discount? disc,
    Map<String, Map<String, int>>? special,
    this.example = false,
    this.lastUsed = 0,
  }) : disc = disc ?? Discount(),
       special = special ?? {};

  final String id;
  String name;
  String phone;
  String note;

  /// The price list their rates start from.
  String list;
  Discount disc;

  /// Fixed rates in paise: special[listId]["productId|variantId"].
  Map<String, Map<String, int>> special;

  /// One of the example customers that come with the app.
  bool example;

  /// When they were last picked, in milliseconds since 1970.
  int lastUsed;

  factory Customer.fromJson(Map<String, dynamic> j) => Customer(
    id: _str(j['id']),
    name: _str(j['name']),
    phone: _str(j['phone']),
    note: _str(j['note']),
    list: _str(j['list']),
    disc: Discount.fromJson(j['disc']),
    special: _moneyTable(j['special']),
    example: j['example'] == true,
    lastUsed: _double(j['lastUsed'])?.round() ?? 0,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'note': note,
    'list': list,
    'disc': disc.toJson(),
    'special': _moneyTableJson(special),
    if (example) 'example': true,
    'lastUsed': lastUsed,
  };

  Customer copy() => Customer.fromJson(toJson());
}

class Settings {
  Settings({
    this.rounding = 100,
    this.bizName = 'Force Fastener',
    this.contact = '',
    this.footer = '',
    this.listDate = '',
    this.lastBackup = 0,
    this.changedAt = 0,
  });

  /// Customer rates are rounded to this many paise: 1, 50, 100 or 500.
  int rounding;
  String bizName;

  /// Shown on messages and price lists, like "98250 00000 · Rajkot".
  String contact;

  /// Note at the bottom of price lists.
  String footer;

  /// Date of the price list, "2026-12-01".
  String listDate;

  /// Milliseconds since 1970.
  int lastBackup;
  int changedAt;

  factory Settings.fromJson(dynamic j, {required String defaultDate}) {
    final m = j is Map ? j : const {};
    final rounding = _double(m['rounding']);
    final biz = _str(m['bizName']).trim();
    final date = _str(m['listDate']).trim();
    return Settings(
      rounding: rounding == null || rounding <= 0 ? 100 : toPaiseStep(rounding),
      bizName: biz.isEmpty ? 'Force Fastener' : biz,
      contact: _str(m['contact']),
      footer: _str(m['footer']),
      listDate: date.isEmpty ? defaultDate : date,
      lastBackup: _double(m['lastBackup'])?.round() ?? 0,
      changedAt: _double(m['changedAt'])?.round() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'rounding': _rupees(rounding),
    'bizName': bizName,
    'contact': contact,
    'footer': footer,
    'listDate': listDate,
    'lastBackup': lastBackup,
    'changedAt': changedAt,
  };

  /// A rounding step in rupees (0.01, 0.5, 1, 5) as paise.
  static int toPaiseStep(double rupees) {
    final p = (rupees * 100).round();
    return p < 1 ? 1 : p;
  }
}

/// All the app's data.
class Book {
  Book({
    required this.settings,
    required this.lists,
    required this.cats,
    required this.products,
    required this.customers,
    List<String>? seeded,
    this.appliedUpdate,
  }) : seeded = seeded ?? [];

  static const appId = 'force-fastener-rates';

  Settings settings;
  List<PriceList> lists;
  List<ProductCategory> cats;
  List<Product> products;
  List<Customer> customers;

  /// Categories that came with the app and were already added once (a deleted one stays deleted).
  List<String> seeded;

  /// The last price update that came with the app and was applied.
  String? appliedUpdate;

  /// Reads the data of the app or of a backup file; null when it isn't Force Fastener data.
  static Book? tryFromJson(dynamic j, {required String defaultDate}) {
    if (j is! Map) return null;
    if (j['app'] != appId || j['settings'] is! Map) return null;
    final lists = j['lists'];
    if (lists is! List || lists.isEmpty) return null;
    if (j['cats'] is! List || j['products'] is! List || j['customers'] is! List) return null;
    try {
      final seeded = j['seeded'];
      return Book(
        settings: Settings.fromJson(j['settings'], defaultDate: defaultDate),
        lists: _list(lists).map(PriceList.fromJson).toList(),
        cats: _list(j['cats']).map(ProductCategory.fromJson).toList(),
        products: _list(j['products']).map(Product.fromJson).toList(),
        customers: _list(j['customers']).map(Customer.fromJson).toList(),
        seeded: seeded is List ? seeded.map((e) => '$e').toList() : null,
        appliedUpdate: j['appliedUpdate'] is String ? j['appliedUpdate'] as String : null,
      );
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> toJson() => {
    'app': appId,
    'v': 2,
    'settings': settings.toJson(),
    'lists': lists.map((l) => l.toJson()).toList(),
    'cats': cats.map((c) => c.toJson()).toList(),
    'products': products.map((p) => p.toJson()).toList(),
    'seeded': seeded,
    'appliedUpdate': appliedUpdate,
    'customers': customers.map((c) => c.toJson()).toList(),
  };

  Book copy() => Book.tryFromJson(toJson(), defaultDate: settings.listDate)!;

  PriceList listById(String id) {
    for (final l in lists) {
      if (l.id == id) return l;
    }
    return lists.first;
  }

  bool hasList(String id) => lists.any((l) => l.id == id);

  ProductCategory? catById(String id) {
    for (final c in cats) {
      if (c.id == id) return c;
    }
    return null;
  }

  Product? productById(String id) {
    for (final p in products) {
      if (p.id == id) return p;
    }
    return null;
  }

  Customer? customerById(String? id) {
    if (id == null) return null;
    for (final c in customers) {
      if (c.id == id) return c;
    }
    return null;
  }
}

// ---------------- JSON helpers ----------------

String _str(dynamic v, [String fallback = '']) => v == null ? fallback : '$v';

List<Map<String, dynamic>> _list(dynamic v) {
  if (v is! List) return [];
  return [
    for (final e in v)
      if (e is Map) Map<String, dynamic>.from(e),
  ];
}

double? _double(dynamic v) {
  if (v is num) return v.isFinite ? v.toDouble() : null;
  if (v is String) {
    final t = v.replaceAll(RegExp(r'[₹,\s]'), '');
    if (t.isEmpty) return null;
    final n = double.tryParse(t);
    return n != null && n.isFinite ? n : null;
  }
  return null;
}

double? _positive(double? v) => v == null || v <= 0 ? null : v;

/// A whole number stays an int in JSON (148), anything else a double (131.5).
num _num(double v) => v == v.roundToDouble() ? v.round() : v;

/// Paise as rupees for JSON: 14800 → 148, 13150 → 131.5.
num _rupees(int paise) => paise % 100 == 0 ? paise ~/ 100 : paise / 100;

Map<String, Map<String, int>> _moneyTable(dynamic v) {
  final out = <String, Map<String, int>>{};
  if (v is! Map) return out;
  for (final row in v.entries) {
    final inner = <String, int>{};
    final cells = row.value;
    if (cells is Map) {
      for (final cell in cells.entries) {
        final rupees = _double(cell.value);
        if (rupees != null && rupees >= 0) inner['${cell.key}'] = (rupees * 100).round();
      }
    }
    out['${row.key}'] = inner;
  }
  return out;
}

Map<String, dynamic> _moneyTableJson(Map<String, Map<String, int>> t) => {
  for (final e in t.entries) e.key: {for (final i in e.value.entries) i.key: _rupees(i.value)},
};
