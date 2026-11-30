// Searching the rate tables: "625", "6x25", "6 25", "50", "6.5", and words like
// "black", "ss", "pan" that pick categories or columns.

import '../model/book.dart';
import 'format.dart';
import 'rates.dart';

class SizeQuery {
  const SizeQuery({this.gauge, this.length, this.digits});

  /// "6x25": gauge 6, length starting with 25.
  final String? gauge;
  final String? length;

  /// A single number: sizes whose digits start with it ("625" finds 6×25).
  final String? digits;
}

class Query {
  const Query(this.size, this.words);

  final SizeQuery? size;
  final List<String> words;
}

final _number = RegExp(r'^\d+(\.\d+)?$');

Query? parseQuery(String raw) {
  var q = raw.toLowerCase().replaceAll(RegExp('[×*]'), 'x').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (q.isEmpty) return null;
  SizeQuery? size;
  final sm = RegExp(r'(\d+(?:\.\d+)?)\s*x\s*(\d*(?:\.\d*)?)').firstMatch(q);
  if (sm != null) {
    size = SizeQuery(gauge: sm.group(1), length: sm.group(2) ?? '');
    q = q.replaceFirst(sm.group(0)!, ' ');
  }
  final tokens = q.split(' ').where((t) => t.isNotEmpty).toList();
  final nums = tokens.where((w) => _number.hasMatch(w)).toList();
  final words = tokens.where((w) => !_number.hasMatch(w)).toList();
  if (size == null) {
    if (nums.length >= 2) {
      size = SizeQuery(gauge: nums[0], length: nums[1]);
    } else if (nums.length == 1) {
      size = SizeQuery(digits: nums[0]);
    }
  }
  return Query(size, words);
}

bool sizeMatches(Product p, SizeQuery? size) {
  if (size == null) return true;
  final parts = sizeParts(p.size);
  final g = parts[0];
  final l = parts[1];
  final digits = size.digits;
  if (digits != null) return '$g$l'.startsWith(digits) || l.startsWith(digits);
  return g == size.gauge && l.startsWith(size.length ?? '');
}

/// What one category shows for a search: its matching columns and sizes.
class CatView {
  const CatView(this.cat, this.variants, this.prods);

  final ProductCategory cat;
  final List<Variant> variants;
  final List<Product> prods;
}

/// The part of a category that matches, or null when nothing does.
CatView? catView(Book book, ProductCategory cat, Query? q) {
  var variants = cat.variants;
  if (q != null && q.words.isNotEmpty) {
    final catName = cat.name.toLowerCase().replaceAll('.', '');
    for (final w0 in q.words) {
      final w = w0.replaceAll('.', '');
      if (w.isEmpty || catName.contains(w)) continue;
      final vs = variants.where((v) => v.name.toLowerCase().contains(w)).toList();
      if (vs.isEmpty) return null;
      variants = vs;
    }
  }
  final prods = book.productsOf(cat.id).where((p) => sizeMatches(p, q?.size)).toList();
  if (prods.isEmpty || variants.isEmpty) return null;
  return CatView(cat, variants, prods);
}
