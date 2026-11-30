// Where each rate table goes on the A4 pages of a price list.
//
// Pages are 1654 × 2339 px (A4 at 200 dpi). Tables with up to 3 rate columns go in two
// columns; wider ones take the full width. A table splits only between gauge groups
// (6×… / 8×…), continues left → right → next page, and a new table never starts in a
// column with room for fewer than 8 rows.

import '../logic/rates.dart';
import '../logic/search.dart';
import '../model/book.dart';

const double pageW = 1654;
const double pageH = 2339;
const double pageMargin = 96;

/// Heights of the parts of a table, in page pixels.
class TableMetrics {
  const TableMetrics({this.title = 74, this.head = 62, this.row = 58, this.gap = 18});

  final double title;
  final double head;
  final double row;

  /// Space between gauge groups.
  final double gap;
}

/// One line of a table: a size, or a gap between gauge groups.
class RowItem {
  const RowItem(this.product);
  const RowItem.gap() : product = null;

  final Product? product;
  bool get isGap => product == null;
}

/// A table, or part of one, on a page.
class Block {
  const Block({
    required this.view,
    required this.items,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    required this.contd,
  });

  final CatView view;
  final List<RowItem> items;
  final double x;
  final double y;
  final double w;

  /// Height of the rows (without the title and header).
  final double h;

  /// Continues a table from the column or page before.
  final bool contd;
}

class PageLayout {
  final List<Block> blocks = [];
}

List<RowItem> rowItems(CatView view) {
  final items = <RowItem>[];
  String? lastGauge;
  for (final p in view.prods) {
    final g = gaugeOf(p);
    if (lastGauge != null && g != lastGauge) items.add(const RowItem.gap());
    lastGauge = g;
    items.add(RowItem(p));
  }
  return items;
}

List<PageLayout> layoutPages(
  List<CatView> views, {
  required TableMetrics m,
  double firstTop = 494,
  double laterTop = 236,
  double bottom = pageH - pageMargin - 120,
}) {
  const gutter = 44.0;
  const minStart = 8;
  const colW = (pageW - 2 * pageMargin - gutter) / 2;
  const fullW = pageW - 2 * pageMargin;
  double itemH(RowItem it) => it.isGap ? m.gap : m.row;

  final pages = <PageLayout>[];
  late PageLayout page;
  late double top;
  var cols = <double>[0, 0];
  void newPage() {
    page = PageLayout();
    pages.add(page);
    top = pages.length == 1 ? firstTop : laterTop;
    cols = [top, top];
  }

  newPage();
  final soloH = views.length == 1 ? rowItems(views.first).fold<double>(0, (a, it) => a + itemH(it)) : 0.0;
  final soloNarrow = views.length == 1 && views.first.variants.length <= 3 && soloH <= bottom - firstTop - m.title - m.head;

  for (final view in views) {
    var items = rowItems(view);
    final narrow = view.variants.length <= 3;
    var contd = false;
    var guard = 0;
    var lastCi = -1;
    while (items.isNotEmpty && guard++ < 400) {
      final double x;
      final double w;
      final double y;
      var ci = -1;
      if (soloNarrow) {
        w = colW;
        x = (pageW - colW) / 2;
        y = cols[0];
      } else if (narrow) {
        if (contd) {
          // Keep the reading order: left column, right column, next page.
          ci = lastCi + 1;
          if (ci > 1) {
            newPage();
            ci = 0;
          }
        } else {
          ci = cols[0] <= cols[1] ? 0 : 1;
        }
        w = colW;
        x = pageMargin + ci * (colW + gutter);
        y = cols[ci];
      } else {
        w = fullW;
        x = pageMargin;
        y = cols[0] > cols[1] ? cols[0] : cols[1];
      }
      final fresh = y == top;
      final avail = bottom - y - m.title - m.head;
      var n = 0;
      var h = 0.0;
      var take = 0;
      var takeH = 0.0;
      while (n < items.length && h + itemH(items[n]) <= avail) {
        h += itemH(items[n]);
        n++;
        if (n == items.length || items[n].isGap) {
          take = n;
          takeH = h;
        }
      }
      if (take == 0 && fresh) {
        take = n;
        takeH = h;
        while (take > 0 && items[take - 1].isGap) {
          take--;
          takeH -= m.gap;
        }
      }
      final rowsLeft = items.where((i) => !i.isGap).length;
      final takeRows = items.take(take).where((i) => !i.isGap).length;
      final need = contd ? 1 : (rowsLeft < minStart ? rowsLeft : minStart);
      if (takeRows < need && !fresh) {
        if (narrow && !soloNarrow) {
          cols[ci] = bottom;
          if (contd) lastCi = ci;
        } else {
          cols = [bottom, bottom];
        }
        if (cols[0] >= bottom && cols[1] >= bottom) newPage();
        continue;
      }
      if (take == 0) {
        take = 1;
        takeH = itemH(items[0]);
      }
      final chunk = items.sublist(0, take);
      items = items.sublist(take);
      while (items.isNotEmpty && items.first.isGap) {
        items = items.sublist(1);
      }
      page.blocks.add(Block(view: view, items: chunk, x: x, y: y, w: w, h: takeH, contd: contd));
      final endY = y + m.title + m.head + takeH + 40;
      if (soloNarrow || !narrow) {
        cols = [endY, endY];
      } else {
        cols[ci] = endY;
      }
      contd = true;
      lastCi = ci;
    }
  }
  return pages;
}

/// Lays out the tables with the tallest rows that still need no more pages than the
/// shortest rows would, like the old app.
({List<PageLayout> pages, TableMetrics metrics}) layoutPriceList(List<CatView> views) {
  final fewest = layoutPages(views, m: const TableMetrics(row: 58)).length;
  for (var rh = 80.0; ; rh -= 4) {
    final m = TableMetrics(row: rh);
    final pages = layoutPages(views, m: m);
    if (pages.length <= fewest || rh <= 58) return (pages: pages, metrics: m);
  }
}
