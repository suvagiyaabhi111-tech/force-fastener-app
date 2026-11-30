// How a customer's rate is worked out:
// 1. Start from the price in their list (Regular or Bill). An item with no Bill price uses the Regular price.
// 2. A % discount comes off that price; "5+2" means 5% off, then 2% off that.
//    A ₹ discount takes that many rupees off every box.
// 3. A margin works the other way: a % or ₹ per box on top of the list price.
// 4. A special rate replaces all of that for one item.
// 5. The result is rounded to the step in Settings (₹1 unless changed).

import '../model/book.dart';
import 'format.dart';

/// A customer's discount or margin, read from what was typed.
class DiscInfo {
  const DiscInfo.invalid() : error = true, isAmount = false, up = false, amount = 0, parts = const [], factor = 1;
  const DiscInfo.amount(this.amount, {required this.up}) : error = false, isAmount = true, parts = const [], factor = 1;
  const DiscInfo.percent(this.parts, this.factor, {required this.up}) : error = false, isAmount = false, amount = 0;

  /// What was typed isn't a valid discount.
  final bool error;
  final bool isAmount;

  /// A margin (added on top) rather than a discount.
  final bool up;

  /// Rupees per box, in paise, for an amount.
  final int amount;

  /// The percentages, like [5, 2] for "5+2".
  final List<double> parts;

  /// What the list price is multiplied by.
  final double factor;
}

/// Reads a discount or margin. Null when there is none (empty, or zero).
DiscInfo? parseDisc(Discount? disc) {
  if (disc == null) return null;
  final raw = disc.value.trim();
  if (raw.isEmpty) return null;
  final up = disc.up;
  if (disc.isAmount) {
    final n = double.tryParse(raw.replaceAll(RegExp(r'[₹,\s]'), ''));
    if (n == null || !n.isFinite || n < 0) return const DiscInfo.invalid();
    return n == 0 ? null : DiscInfo.amount(toPaise(n), up: up);
  }
  final pieces = raw.replaceAll('%', '').split('+').map((s) => s.trim()).toList();
  final number = RegExp(r'^\d+(\.\d+)?$');
  if (pieces.any((s) => !number.hasMatch(s))) return const DiscInfo.invalid();
  final nums = pieces.map(double.parse).toList();
  if (nums.any((n) => up ? n > 1000 : n >= 100)) return const DiscInfo.invalid();
  var factor = 1.0;
  for (final p in nums) {
    factor *= up ? 1 + p / 100 : 1 - p / 100;
  }
  if (factor == 1) return null;
  return DiscInfo.percent(nums, factor, up: up);
}

/// Where a rate came from.
enum Basis { special, none, list, pct, amt }

class RateInfo {
  const RateInfo({required this.rate, required this.list, required this.basis, this.raw, this.disc, this.fallback = false});

  /// The customer's rate per box in paise; null when the item has no price.
  final int? rate;

  /// The list price it started from.
  final int? list;
  final Basis basis;

  /// The rate before rounding, in paise.
  final double? raw;
  final DiscInfo? disc;

  /// The item has no price in this list, so the first list's price was used.
  final bool fallback;
}

String keyOf(String productId, String variantId) => '$productId|$variantId';

extension BookRates on Book {
  /// Rounds paise to the step in Settings.
  int roundTo(double paise) {
    final r = settings.rounding < 1 ? 1 : settings.rounding;
    // Fixing to 6 decimals first keeps 140.4999999 from rounding down.
    final steps = double.parse((paise / r).toStringAsFixed(6));
    return steps.round() * r;
  }

  /// The price typed in a list, or null.
  int? priceVal(Product p, String listId, String variantId) => p.price[listId]?[variantId];

  /// The price used for a list: its own, or else the first list's.
  ({int? value, bool fallback}) effPrice(Product p, String listId, String variantId) {
    final v = priceVal(p, listId, variantId);
    if (v != null) return (value: v, fallback: false);
    final base = lists.first.id;
    if (listId != base) {
      final b = priceVal(p, base, variantId);
      if (b != null) return (value: b, fallback: true);
    }
    return (value: null, fallback: false);
  }

  int? specialOf(Customer? c, String productId, String variantId, String listId) => c?.special[listId]?[keyOf(productId, variantId)];

  RateInfo rateInfo(Customer? c, Product p, String variantId, String listId) {
    final e = effPrice(p, listId, variantId);
    final list = e.value;
    final sp = specialOf(c, p.id, variantId, listId);
    if (sp != null) return RateInfo(rate: sp, list: list, basis: Basis.special, fallback: e.fallback);
    if (list == null) return const RateInfo(rate: null, list: null, basis: Basis.none);
    final d = c == null ? null : parseDisc(c.disc);
    if (d == null || d.error) return RateInfo(rate: list, list: list, basis: Basis.list, fallback: e.fallback);
    final double raw;
    if (d.isAmount) {
      raw = (d.up ? list + d.amount : (list - d.amount).clamp(0, list)).toDouble();
    } else {
      raw = list * d.factor;
    }
    return RateInfo(rate: roundTo(raw), list: list, basis: d.isAmount ? Basis.amt : Basis.pct, raw: raw, disc: d, fallback: e.fallback);
  }

  /// The rate with GST on top, when the list adds GST; otherwise null.
  int? gstOf(int? rate, String listId) {
    final g = listById(listId).gst;
    if (g == 0 || rate == null) return null;
    return roundTo(rate * (1 + g / 100));
  }

  int specialCount(Customer c) {
    var n = 0;
    for (final row in c.special.values) {
      n += row.length;
    }
    return n;
  }

  /// Sizes of a category, smallest first: by gauge, then length.
  List<Product> productsOf(String catId, [List<Product>? from]) => sortProducts((from ?? products).where((p) => p.cat == catId));
}

List<Product> sortProducts(Iterable<Product> items) {
  final out = items.toList();
  out.sort((a, b) {
    final pa = sizeParts(a.size);
    final pb = sizeParts(b.size);
    final g = leadingNumber(pa[0]).compareTo(leadingNumber(pb[0]));
    if (g != 0) return g;
    final l = leadingNumber(pa[1]).compareTo(leadingNumber(pb[1]));
    if (l != 0) return l;
    return a.size.compareTo(b.size);
  });
  return out;
}

/// The gauge of a size: "6" for 6x25.
String gaugeOf(Product p) => sizeParts(p.size)[0];

/// "Drywall Screw 6×25 Black"; the type is left out when the category has only one.
String itemName(ProductCategory cat, Product p, Variant v) =>
    '${cat.name} ${fmtSize(p.size)}${cat.variants.length == 1 ? '' : ' ${v.name}'}';
