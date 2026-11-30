import 'package:flutter/material.dart';

import '../data/seed.dart';
import '../logic/format.dart';
import '../logic/labels.dart';
import '../logic/rates.dart';
import '../logic/search.dart';
import '../model/book.dart';
import 'customer_picker.dart';
import 'rate_sheet.dart';
import 'theme.dart';
import 'widgets.dart';

/// Rates: pick a customer at the top, search a size, and read their rate for every size and type.
class RatesTab extends StatefulWidget {
  const RatesTab({super.key});

  @override
  State<RatesTab> createState() => _RatesTabState();
}

class _RatesTabState extends State<RatesTab> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final book = store.book;
    final ui = store.ui;
    final t = context.t;
    final pal = context.pal;
    final c = book.customerById(ui.cust);
    final query = parseQuery(_search.text);
    final views = <CatView>[];
    for (final cat in book.cats) {
      if (ui.cat != 'all' && cat.id != ui.cat) continue;
      final v = catView(book, cat, query);
      if (v != null) views.add(v);
    }
    final list = book.listById(ui.list);
    final hasSpecial =
        c != null &&
        views.any((v) => v.prods.any((p) => v.variants.any((vv) => book.specialOf(c, p.id, vv.id, ui.list) != null)));
    final update = Seed.instance.update;

    return Column(
      children: [
        const _CustomerStrip(),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            children: [
              SearchBox(
                controller: _search,
                hint: t.searchPh,
                clearLabel: t.searchClear,
                onChanged: (_) => setState(() {}),
              ),
              if (book.cats.length >= 2) ...[
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    spacing: 8,
                    children: [
                      CatChip(label: t.all, selected: ui.cat == 'all', onTap: () => store.setRatesCat('all')),
                      for (final cat in book.cats)
                        CatChip(label: shortCat(cat.name), selected: ui.cat == cat.id, onTap: () => store.setRatesCat(cat.id)),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              if (update != null && ui.updNotice == update.id) ...[
                NoteBanner(
                  text: t.updBanner(
                    fmtIsoDate(update.date, ui.lang, long: true),
                    [for (final id in update.cats) book.catById(id)?.name].whereType<String>().join(', '),
                  ),
                  action: t.ok,
                  onAction: store.dismissUpdate,
                ),
                const SizedBox(height: 14),
              ],
              if (book.products.isEmpty)
                EmptyBox(text: t.noProducts)
              else if (views.isEmpty)
                EmptyBox(
                  text: t.noMatch(_search.text),
                  button: AppButton(
                    label: t.searchClear,
                    small: true,
                    onPressed: () => setState(_search.clear),
                  ),
                )
              else
                for (final v in views) ...[
                  RatePlate(view: v, customer: c, listId: ui.list),
                  const SizedBox(height: 14),
                ],
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    Text(t.listAsOf(list.name, fmtIsoDate(book.settings.listDate, ui.lang)), style: body(12.5, pal.muted)),
                    if (hasSpecial)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            margin: const EdgeInsets.only(top: 6, right: 6),
                            decoration: const BoxDecoration(color: Palette.gold, shape: BoxShape.circle),
                          ),
                          Expanded(child: Text(t.specialLegend, style: body(12.5, pal.muted))),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// "Drywall Screw" → "Drywall" for the chips.
String shortCat(String name) {
  final s = name.replaceAll(RegExp(r'\s*screws?\s*$', caseSensitive: false), '').trim();
  return s.isEmpty ? name : s;
}

/// The white strip under the brand bar: whose rates are shown, and which list.
class _CustomerStrip extends StatelessWidget {
  const _CustomerStrip();

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final book = store.book;
    final t = context.t;
    final pal = context.pal;
    final gu = context.gu;
    final c = book.customerById(store.ui.cust);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: pal.surface,
        border: Border(bottom: BorderSide(color: pal.line)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 16, 8),
        child: Row(
          spacing: 10,
          children: [
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => openCustomerPicker(context, current: store.ui.cust, onPick: store.pickRatesCustomer),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
                  child: Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(caps(t.ratesFor, gu), maxLines: 1, style: eyebrow(pal.goldInk, gu: gu, size: 10.5)),
                            Text(
                              c == null ? t.listPriceName : c.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: display(18, FontWeight.w800, c == null ? pal.muted : pal.text, height: 1.25),
                            ),
                            Text(
                              c == null ? t.listPriceSub : custSummary(book, c, t),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: body(12.5, pal.muted, height: 1.3),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.expand_more_rounded, color: pal.muted, size: 22),
                    ],
                  ),
                ),
              ),
            ),
            if (book.lists.length > 1)
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Seg<String>(
                    compact: true,
                    options: [for (final l in book.lists) (l.id, l.name)],
                    value: store.ui.list,
                    onChanged: store.setRatesList,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// One category as a rate table: sizes down the side, a column for each type.
class RatePlate extends StatelessWidget {
  const RatePlate({super.key, required this.view, required this.customer, required this.listId});

  final CatView view;
  final Customer? customer;
  final String listId;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final t = context.t;
    final gu = context.gu;
    final book = context.store.book;
    final cat = view.cat;
    final single = cat.variants.length == 1;
    final scaler = MediaQuery.textScalerOf(context);

    double measure(String s, TextStyle style) {
      final tp = TextPainter(
        text: TextSpan(text: s, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final w = tp.width;
      tp.dispose();
      return w;
    }

    final sizeStyle = display(15.5, FontWeight.w800, pal.text, height: 1);
    final pcsStyle = display(12.5, FontWeight.w500, pal.muted, height: 1);
    var sizeW = measure(caps(t.colSize, gu), eyebrow(pal.muted, gu: gu, size: 10, spacing: 0.6)) + 14 + 4;
    var pcsW = measure(caps(t.colPcs, gu), eyebrow(pal.muted, gu: gu, size: 10, spacing: 0.6)) + 10;
    for (final p in view.prods) {
      final s = measure(fmtSize(p.size), sizeStyle) + 14 + 12;
      if (s > sizeW) sizeW = s;
      final q = measure(p.pcs == null ? '' : '${p.pcs}', pcsStyle) + 10;
      if (q > pcsW) pcsW = q;
    }

    final rows = <Widget>[];
    String? lastGauge;
    var z = 0;
    for (final p in view.prods) {
      final g = gaugeOf(p);
      if (lastGauge != null && g != lastGauge) {
        rows.add(
          Container(
            height: 9,
            decoration: BoxDecoration(
              color: pal.bg,
              border: Border(top: BorderSide(color: pal.lineSoft)),
            ),
          ),
        );
        z = 0;
      }
      lastGauge = g;
      rows.add(
        _RateRow(product: p, view: view, customer: customer, listId: listId, zebra: z.isOdd, sizeW: sizeW, pcsW: pcsW, book: book),
      );
      z++;
    }

    return Semantics(
      container: true,
      label: cat.name,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: pal.surface,
          border: Border.all(color: pal.line),
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [
            BoxShadow(color: Color(0x1411233A), blurRadius: 2, offset: Offset(0, 1)),
            BoxShadow(color: Color(0x0F11233A), blurRadius: 18, offset: Offset(0, 6)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: pal.bar,
              padding: const EdgeInsets.fromLTRB(14, 11, 14, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                spacing: 10,
                children: [
                  Expanded(
                    child: Text(
                      caps(cat.name, gu),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: display(13.5, FontWeight.w800, Palette.white, spacing: gu ? 0 : 1.35),
                    ),
                  ),
                  Text(t.perBoxUnit, maxLines: 1, style: display(11, FontWeight.w700, Palette.gold, spacing: gu ? 0 : 0.5)),
                ],
              ),
            ),
            ExcludeSemantics(
              child: Container(
                color: pal.surface2,
                padding: const EdgeInsets.fromLTRB(0, 8, 0, 7),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    SizedBox(
                      width: sizeW,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 14),
                        child: Text(caps(t.colSize, gu), maxLines: 1, style: eyebrow(pal.muted, gu: gu, size: 10, spacing: 0.6)),
                      ),
                    ),
                    SizedBox(
                      width: pcsW,
                      child: Text(caps(t.colPcs, gu), maxLines: 1, style: eyebrow(pal.muted, gu: gu, size: 10, spacing: 0.6)),
                    ),
                    for (final v in view.variants)
                      Expanded(
                        child: Column(
                          spacing: 4,
                          children: [
                            VariantMark(v, size: 13),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: Text(
                                single ? caps(t.colRate, gu) : caps(v.name, gu),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: eyebrow(pal.muted, gu: gu, size: 10, spacing: 0.6),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            ...rows,
          ],
        ),
      ),
    );
  }
}

class _RateRow extends StatelessWidget {
  const _RateRow({
    required this.product,
    required this.view,
    required this.customer,
    required this.listId,
    required this.zebra,
    required this.sizeW,
    required this.pcsW,
    required this.book,
  });

  final Product product;
  final CatView view;
  final Customer? customer;
  final String listId;
  final bool zebra;
  final double sizeW;
  final double pcsW;
  final Book book;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final p = product;
    return Container(
      decoration: BoxDecoration(
        color: zebra ? pal.zebra : pal.surface,
        border: Border(top: BorderSide(color: pal.lineSoft)),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: sizeW,
              child: Padding(
                padding: const EdgeInsets.only(left: 14, right: 12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(fmtSize(p.size), maxLines: 1, style: display(15.5, FontWeight.w800, pal.text, height: 1)),
                ),
              ),
            ),
            SizedBox(
              width: pcsW,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(p.pcs == null ? '' : '${p.pcs}', maxLines: 1, style: display(12.5, FontWeight.w500, pal.muted, height: 1)),
              ),
            ),
            for (final v in view.variants) Expanded(child: _RateCell(product: p, cat: view.cat, variant: v, customer: customer, listId: listId, book: book)),
          ],
        ),
      ),
    );
  }
}

class _RateCell extends StatelessWidget {
  const _RateCell({
    required this.product,
    required this.cat,
    required this.variant,
    required this.customer,
    required this.listId,
    required this.book,
  });

  final Product product;
  final ProductCategory cat;
  final Variant variant;
  final Customer? customer;
  final String listId;
  final Book book;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final ri = book.rateInfo(customer, product, variant.id, listId);
    final rate = ri.rate;
    final special = ri.basis == Basis.special;
    final label = '${itemName(cat, product, variant)}: ${fmtRs(rate)}';
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: () => openRateSheet(context, product, cat, variant),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: pal.lineSoft)),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        rate == null ? '—' : fmtNum(rate),
                        maxLines: 1,
                        style: display(
                          17.5,
                          rate == null ? FontWeight.w500 : FontWeight.w700,
                          rate == null ? pal.muted : (special ? pal.goldInk : pal.text),
                          height: 1,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (special)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(color: Palette.gold, shape: BoxShape.circle),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
