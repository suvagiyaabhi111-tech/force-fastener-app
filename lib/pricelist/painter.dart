// Draws price list pages: the same design as the old app's PDF.

import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../data/ui_prefs.dart';
import '../l10n/app_localizations.dart';
import '../logic/format.dart';
import '../logic/labels.dart';
import '../logic/rates.dart';
import '../logic/search.dart';
import '../model/book.dart';
import 'layout.dart';

/// Colours of the printed price list (always light).
class PageColors {
  static const navy = Color(0xFF15304B);
  static const gold = Color(0xFFB4976D);
  static const goldLight = Color(0xFFD8C29C);
  static const goldInk = Color(0xFF86673A);
  static const text = Color(0xFF12233A);
  static const muted = Color(0xFF5B6A7C);
  static const line = Color(0xFFD3DCE6);
  static const lineSoft = Color(0xFFE4EAF0);
  static const zebra = Color(0xFFF6F8FB);
  static const head = Color(0xFFEDF1F5);
  static const panel = Color(0xFFF2F5F8);
  static const gap = Color(0xFFEEF2F6);
  static const white = Color(0xFFFFFFFF);
}

/// Metal colours of the finish swatches, light to dark.
const swatchStops = <String, List<Color>>{
  'nickel': [Color(0xFFFBFCFD), Color(0xFFC3CBD3), Color(0xFFEEF1F4), Color(0xFFA3ADB8)],
  'black': [Color(0xFF5E636A), Color(0xFF1A1C1F), Color(0xFF3A3E43), Color(0xFF202326)],
  'antique': [Color(0xFFDDBA82), Color(0xFF8A6531), Color(0xFFB88F55), Color(0xFF76562A)],
  'zinc': [Color(0xFFF3F7FB), Color(0xFFAFC0D1), Color(0xFFE2EAF2), Color(0xFF9AADC1)],
  'other': [Color(0xFFE6EAEE), Color(0xFFAEB8C3), Color(0xFFD8DEE5), Color(0xFF97A2AE)],
};

/// Which swatch a finish gets, from its name.
String swatchKey(Variant v) {
  final k = '${v.id} ${v.name}'.toLowerCase();
  if (RegExp('nick|nikal|nickle').hasMatch(k)) return 'nickel';
  if (RegExp('black|kala').hasMatch(k)) return 'black';
  if (RegExp('antiq|brass|bronze|gold').hasMatch(k)) return 'antique';
  if (RegExp('zinc|zink|rate').hasMatch(k)) return 'zinc';
  return 'other';
}

/// 'csk' or 'pan' for screw-head columns, null for finishes.
String? headKey(Variant v) {
  final s = '${v.id} ${v.name}'.toLowerCase();
  if (RegExp(r'\bcsk\b|counter ?sunk|flat head').hasMatch(s)) return 'csk';
  if (RegExp(r'\bpan\b').hasMatch(s)) return 'pan';
  return null;
}

/// A round metal swatch.
void paintSwatch(Canvas canvas, Variant v, Offset c, double r, {Color ring = const Color(0x4D000000)}) {
  final stops = swatchStops[swatchKey(v)]!;
  final paint = Paint()
    ..shader = ui.Gradient.linear(c - Offset(r, r), c + Offset(r, r), stops, [
      for (var i = 0; i < stops.length; i++) i / (stops.length - 1),
    ]);
  canvas.drawCircle(c, r, paint);
  canvas.drawCircle(
    c,
    r,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.18
      ..color = ring,
  );
}

/// A small screw head (CSK or PAN) for screw-type columns, or a swatch for finishes.
void paintVariantMark(Canvas canvas, Variant v, Offset c, double r, Color color) {
  final k = headKey(v);
  if (k == null) {
    paintSwatch(canvas, v, c, r);
    return;
  }
  final s = (r * 2.3) / 16;
  canvas.save();
  canvas.translate(c.dx - 8 * s, c.dy - 8 * s);
  canvas.scale(s, s);
  final paint = Paint()..color = color;
  final path = Path();
  if (k == 'csk') {
    path
      ..moveTo(1.5, 3.5)
      ..lineTo(14.5, 3.5)
      ..lineTo(9.6, 8)
      ..lineTo(6.4, 8)
      ..close();
  } else {
    path
      ..moveTo(2, 8)
      ..lineTo(2, 6.6)
      ..cubicTo(2, 4.4, 4.7, 3, 8, 3)
      ..cubicTo(11.3, 3, 14, 4.4, 14, 6.6)
      ..lineTo(14, 8)
      ..close();
  }
  canvas.drawPath(path, paint);
  canvas.drawRect(const Rect.fromLTWH(6.6, 8, 2.8, 6.5), Paint()..color = color.withAlpha(128));
  canvas.restore();
}

/// Writes text on the page the way the old app's canvas did: x/y is the baseline start,
/// or the vertical middle for table cells.
class _Pen {
  _Pen(this.canvas);

  final Canvas canvas;

  static TextPainter _painter(String text, double size, FontWeight weight, Color color, double spacing) {
    return TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'Montserrat',
          fontFamilyFallback: const ['NotoSansGujarati'],
          fontSize: size,
          fontWeight: weight,
          color: color,
          letterSpacing: spacing,
          height: 1.2,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
  }

  static double width(String text, double size, FontWeight weight, {double spacing = 0}) {
    final tp = _painter(text, size, weight, const Color(0xFF000000), spacing);
    final w = tp.width;
    tp.dispose();
    return w;
  }

  /// The text, cut with "…" to fit [maxW].
  static String fit(String s, double maxW, double size, FontWeight weight, {double spacing = 0}) {
    if (width(s, size, weight, spacing: spacing) <= maxW) return s;
    var lo = 0;
    var hi = s.length;
    while (lo < hi) {
      final mid = (lo + hi + 1) >> 1;
      if (width('${s.substring(0, mid)}…', size, weight, spacing: spacing) <= maxW) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return '${s.substring(0, lo)}…';
  }

  void text(
    String text,
    double x,
    double y,
    double size,
    FontWeight weight,
    Color color, {
    double spacing = 0,
    TextAlign align = TextAlign.left,
    bool middle = false,
  }) {
    final tp = _painter(text, size, weight, color, spacing);
    final baseline = tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    final dx = align == TextAlign.right
        ? x - tp.width
        : align == TextAlign.center
        ? x - tp.width / 2
        : x;
    final by = middle ? y + size * 0.35 : y;
    tp.paint(canvas, Offset(dx, by - baseline));
    tp.dispose();
  }
}

/// A price list ready to draw: what it holds, in which language, on how many pages.
class PriceListDoc {
  factory PriceListDoc(Book book, ShareOptions options, {ui.Image? mark}) {
    final t = lookupL10n(ui.Locale(options.lang == 'gu' ? 'gu' : 'en'));
    final views = shareSelection(book, options);
    final lay = layoutPriceList(views);
    return PriceListDoc._(book, options, t, mark, book.customerById(options.cust), views, lay.pages, lay.metrics);
  }

  PriceListDoc._(this.book, this.options, this.t, this.mark, this.cust, this.views, this.pages, this.metrics);

  final Book book;
  final ShareOptions options;

  /// Texts in the price list's language.
  final L10n t;
  final ui.Image? mark;
  final Customer? cust;
  final List<CatView> views;
  final List<PageLayout> pages;
  final TableMetrics metrics;

  bool get isEmpty => views.isEmpty;
  bool get gu => options.lang == 'gu';
  bool get showCust => cust != null && options.showName;
  String get _lang => gu ? 'gu' : 'en';

  /// Draws page [i] at page size (1654 × 2339); scale the canvas for smaller.
  void paintPage(Canvas canvas, int i) {
    canvas.drawRect(const Rect.fromLTWH(0, 0, pageW, pageH), Paint()..color = PageColors.white);
    final pen = _Pen(canvas);
    _header(canvas, pen, i);
    for (final b in pages[i].blocks) {
      _block(canvas, pen, b);
    }
    _footer(canvas, pen, i);
  }

  void _drawMark(Canvas canvas, double x, double y, double h) {
    final img = mark;
    if (img == null) return;
    final w = img.width * h / img.height;
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      Rect.fromLTWH(x, y, w, h),
      Paint()..filterQuality = FilterQuality.high,
    );
  }

  double _markW(double h) {
    final img = mark;
    return img == null ? 0 : img.width * h / img.height;
  }

  void _header(Canvas canvas, _Pen pen, int i) {
    const m = pageMargin;
    final list = book.listById(options.list);
    if (i == 0) {
      const mh = 196.0;
      final mw = _markW(mh);
      _drawMark(canvas, m, 66, mh);
      final tx = m + mw + (mark == null ? 0 : 30);
      pen.text('FORCE', tx, 170, 64, FontWeight.w800, PageColors.navy, spacing: 1);
      final fw = _Pen.width('FORCE ', 64, FontWeight.w800, spacing: 1);
      pen.text('FASTENER', tx + fw, 170, 64, FontWeight.w600, PageColors.navy, spacing: 1);
      pen.text('STRENGTH IN EVERY TURN', tx + 3, 220, 22, FontWeight.w600, PageColors.goldInk, spacing: 6);
      pen.text(t.plPriceList, pageW - m, 146, gu ? 50 : 44, FontWeight.w800, PageColors.navy, spacing: gu ? 0 : 5, align: TextAlign.right);
      pen.text(
        fmtIsoDate(book.settings.listDate, _lang, long: true),
        pageW - m,
        196,
        27,
        FontWeight.w600,
        PageColors.muted,
        align: TextAlign.right,
      );
      if (book.lists.length > 1 && list.id != book.lists.first.id) {
        final label = t.plListRates(list.name).toUpperCase();
        final lw = _Pen.width(label, 22, FontWeight.w700, spacing: 2) + 36;
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(pageW - m - lw, 216, lw, 40), const Radius.circular(20)),
          Paint()..color = PageColors.navy,
        );
        pen.text(label, pageW - m - 18, 244, 22, FontWeight.w700, PageColors.white, spacing: 2, align: TextAlign.right);
      }
      final goldPaint = Paint()
        ..shader = ui.Gradient.linear(
          const Offset(m, 0),
          const Offset(pageW - m, 0),
          const [PageColors.gold, PageColors.goldLight, PageColors.gold],
          const [0, 0.5, 1],
        );
      canvas.drawRect(const Rect.fromLTWH(m, 290, pageW - 2 * m, 5), goldPaint);
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(m, 322, pageW - 2 * m, 128), const Radius.circular(18)),
        Paint()..color = PageColors.panel,
      );
      final gstTxt = list.gst != 0 ? t.plGst(fmtDec(list.gst)) : '';
      final c = cust;
      if (showCust && c != null) {
        pen.text(t.plPreparedFor, m + 34, 372, 21, FontWeight.w700, PageColors.goldInk, spacing: gu ? 0 : 4);
        final name = _Pen.fit(c.name, (pageW - 2 * m) * 0.6, 42, FontWeight.w800);
        pen.text(name, m + 34, 425, 42, FontWeight.w800, PageColors.navy);
        pen.text(t.plRatesIn, pageW - m - 34, gstTxt.isEmpty ? 398 : 378, 25, FontWeight.w600, PageColors.muted, align: TextAlign.right);
        if (gstTxt.isNotEmpty) pen.text(gstTxt, pageW - m - 34, 420, 25, FontWeight.w700, PageColors.navy, align: TextAlign.right);
      } else {
        pen.text(t.plRatesIn, m + 34, 398, 30, FontWeight.w700, PageColors.navy);
        if (gstTxt.isNotEmpty) pen.text(gstTxt, pageW - m - 34, 398, 26, FontWeight.w700, PageColors.navy, align: TextAlign.right);
      }
    } else {
      const mh = 92.0;
      final mw = _markW(mh);
      _drawMark(canvas, m, 62, mh);
      final tx = m + mw + (mark == null ? 0 : 20);
      pen.text('FORCE', tx, 124, 40, FontWeight.w800, PageColors.navy, spacing: 1);
      final fw = _Pen.width('FORCE ', 40, FontWeight.w800, spacing: 1);
      pen.text('FASTENER', tx + fw, 124, 40, FontWeight.w600, PageColors.navy, spacing: 1);
      final who = showCust ? ' · ${cust!.name}' : '';
      final label = _Pen.fit('${t.plPriceList}$who', pageW - 2 * m - 620, 26, FontWeight.w700);
      pen.text(label, pageW - m, 124, 26, FontWeight.w700, PageColors.muted, align: TextAlign.right);
      canvas.drawRect(const Rect.fromLTWH(m, 186, pageW - 2 * m, 4), Paint()..color = PageColors.gold);
    }
  }

  void _footer(Canvas canvas, _Pen pen, int i) {
    const m = pageMargin;
    const y = pageH - m - 84;
    canvas.drawRect(const Rect.fromLTWH(m, y, pageW - 2 * m, 2), Paint()..color = PageColors.line);
    final s = book.settings;
    final first = s.contact.isNotEmpty ? s.contact : s.bizName;
    pen.text(_Pen.fit(first, pageW - 2 * m - 300, 25, FontWeight.w700), m, y + 44, 25, FontWeight.w700, PageColors.navy);
    if (s.footer.isNotEmpty) {
      pen.text(_Pen.fit(s.footer, pageW - 2 * m - 300, 21, FontWeight.w500), m, y + 78, 21, FontWeight.w500, PageColors.muted);
    }
    final n = pages.length;
    final right = n > 1 ? t.plPage('${i + 1}', '$n') : fmtIsoDate(s.listDate, _lang);
    pen.text(right, pageW - m, y + 44, 21, FontWeight.w600, PageColors.muted, align: TextAlign.right);
  }

  void _block(Canvas canvas, _Pen pen, Block b) {
    final view = b.view;
    final x = b.x;
    final y = b.y;
    final w = b.w;
    final single = view.cat.variants.length == 1;
    final nv = view.variants.length;
    final tm = metrics;
    final fs = _clamp((tm.row * 0.46).roundToDouble(), 29, 35);
    var maxSize = 0.0;
    var maxPcs = 0.0;
    for (final p in view.prods) {
      final sw = _Pen.width(fmtSize(p.size), fs, FontWeight.w800);
      if (sw > maxSize) maxSize = sw;
      final pw = _Pen.width(p.pcs == null ? '' : '${p.pcs}', fs - 4, FontWeight.w500);
      if (pw > maxPcs) maxPcs = pw;
    }
    final sizeW = _max(nv == 1 ? w * 0.34 : w * 0.2, maxSize + 28 + 22);
    final pcsW = _max(nv == 1 ? w * 0.28 : w * 0.15, maxPcs + 26);
    final vW = (w - sizeW - pcsW) / nv;
    final totalH = tm.title + tm.head + b.h;
    final outline = RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, totalH), const Radius.circular(16));

    canvas.save();
    canvas.clipRRect(outline);
    canvas.drawRect(Rect.fromLTWH(x, y, w, totalH), Paint()..color = PageColors.white);
    canvas.drawRect(Rect.fromLTWH(x, y, w, tm.title), Paint()..color = PageColors.navy);

    // Title bar: category name, and "₹ per box" on the first part of a table.
    var title = view.cat.name.toUpperCase();
    if (b.contd) title += ' · ${t.plContd}';
    final unit = b.contd ? '' : t.perBoxUnit;
    final uw = unit.isEmpty ? 0.0 : _Pen.width(unit, 20, FontWeight.w700) + 20;
    final roomT = w - 56 - uw;
    var fsT = 27.0;
    var lsT = 3.0;
    while (fsT > 21 && _Pen.width(title, fsT, FontWeight.w800, spacing: lsT) > roomT) {
      fsT--;
      lsT = fsT > 24 ? 3 : 2;
    }
    final titleY = y + tm.title / 2 + 1;
    pen.text(
      _Pen.fit(title, roomT, fsT, FontWeight.w800, spacing: lsT),
      x + 28,
      titleY,
      fsT,
      FontWeight.w800,
      PageColors.white,
      spacing: lsT,
      middle: true,
    );
    if (unit.isNotEmpty) pen.text(unit, x + w - 26, titleY, 20, FontWeight.w700, PageColors.gold, align: TextAlign.right, middle: true);

    // Column headings.
    var yy = y + tm.title;
    canvas.drawRect(Rect.fromLTWH(x, yy, w, tm.head), Paint()..color = PageColors.head);
    final hy = yy + tm.head / 2 + 1;
    final headSize = gu ? 22.0 : 19.0;
    final headSpacing = gu ? 0.0 : 3.0;
    pen.text(t.plSize, x + 28, hy, headSize, FontWeight.w700, PageColors.muted, spacing: headSpacing, middle: true);
    pen.text(t.plPcs, x + sizeW, hy, headSize, FontWeight.w700, PageColors.muted, spacing: headSpacing, middle: true);
    final vSize = gu && single ? 22.0 : 18.0;
    final vSpacing = gu && single ? 0.0 : 1.0;
    for (var i = 0; i < nv; i++) {
      final v = view.variants[i];
      final cx = x + sizeW + pcsW + vW * (i + 0.5);
      final label = _Pen.fit(single ? t.plRate : v.name.toUpperCase(), vW - 40, vSize, FontWeight.w700, spacing: vSpacing);
      final lw = _Pen.width(label, vSize, FontWeight.w700, spacing: vSpacing);
      final start = cx - (lw + 26) / 2;
      paintVariantMark(canvas, v, Offset(start + 9, hy), 9, PageColors.muted);
      pen.text(label, start + 26, hy, vSize, FontWeight.w700, PageColors.muted, spacing: vSpacing, middle: true);
    }
    yy += tm.head;

    // Rows.
    var z = 0;
    for (final it in b.items) {
      final p = it.product;
      if (p == null) {
        canvas.drawRect(Rect.fromLTWH(x, yy, w, tm.gap), Paint()..color = PageColors.gap);
        yy += tm.gap;
        z = 0;
        continue;
      }
      if (z.isOdd) canvas.drawRect(Rect.fromLTWH(x, yy, w, tm.row), Paint()..color = PageColors.zebra);
      canvas.drawRect(Rect.fromLTWH(x, yy, w, 1.5), Paint()..color = PageColors.lineSoft);
      final my = yy + tm.row / 2 + 1;
      pen.text(fmtSize(p.size), x + 28, my, fs, FontWeight.w800, PageColors.navy, middle: true);
      pen.text(p.pcs == null ? '' : '${p.pcs}', x + sizeW, my, fs - 4, FontWeight.w500, PageColors.muted, middle: true);
      for (var i = 0; i < nv; i++) {
        final ri = book.rateInfo(cust, p, view.variants[i].id, options.list);
        final rate = ri.rate;
        pen.text(
          rate == null ? '—' : fmtNum(rate),
          x + sizeW + pcsW + vW * (i + 0.5),
          my,
          fs + 2,
          FontWeight.w700,
          rate == null ? PageColors.muted : PageColors.text,
          align: TextAlign.center,
          middle: true,
        );
      }
      yy += tm.row;
      z++;
    }
    final sep = Paint()..color = PageColors.lineSoft;
    for (var i = 0; i < nv; i++) {
      canvas.drawRect(Rect.fromLTWH(x + sizeW + pcsW + vW * i - 0.75, y + tm.title, 1.5, totalH - tm.title), sep);
    }
    canvas.restore();
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x + 1, y + 1, w - 2, totalH - 2), const Radius.circular(16)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = PageColors.line,
    );
  }
}

double _max(double a, double b) => a > b ? a : b;

double _clamp(double v, double lo, double hi) => v < lo ? lo : (v > hi ? hi : v);
