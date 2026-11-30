import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../logic/format.dart';
import '../logic/labels.dart';
import '../logic/rates.dart';
import '../model/book.dart';
import 'theme.dart';
import 'widgets.dart';

/// The sheet for one rate: how it was worked out, copy or WhatsApp it, set a special rate,
/// see every customer's rate, or change the list price.
Future<void> openRateSheet(BuildContext context, Product p, ProductCategory cat, Variant v) {
  return showSheet<void>(context, (_) => _RateSheet(productId: p.id, catId: cat.id, variantId: v.id));
}

/// How a rate was worked out, in words.
String rateCalc(Book book, RateInfo ri, Customer? c, PriceList list, L10n t) {
  final rate = ri.rate;
  final lp = ri.list;
  String calc;
  if (rate == null) {
    calc = t.noPrice(list.name);
  } else if (ri.basis == Basis.special) {
    calc = lp != null ? t.basisSpecial(list.name, fmtRs(lp)) : t.basisSpecialNolist;
  } else if (ri.basis == Basis.list) {
    calc = c != null ? t.basisListNodisc(list.name) : t.basisListNocust(list.name);
  } else {
    final d = ri.disc!;
    if (ri.basis == Basis.pct) {
      final p = d.parts.map((x) => fmtDec(x)).join('+');
      final raw = double.parse(ri.raw!.toStringAsFixed(6)).round();
      if (raw != rate) {
        calc = d.up
            ? t.basisPctUpRound(list.name, fmtRs(lp), p, fmtRs(raw), fmtRs(rate))
            : t.basisPctRound(list.name, fmtRs(lp), p, fmtRs(raw), fmtRs(rate));
      } else {
        calc = d.up ? t.basisPctUp(list.name, fmtRs(lp), p, fmtRs(rate)) : t.basisPct(list.name, fmtRs(lp), p, fmtRs(rate));
      }
    } else {
      calc = d.up
          ? t.basisAmtUp(list.name, fmtRs(lp), fmtRs(d.amount), fmtRs(rate))
          : t.basisAmt(list.name, fmtRs(lp), fmtRs(d.amount), fmtRs(rate));
    }
  }
  if (ri.fallback) calc += ' ${t.fbNote(list.name, book.lists.first.name)}';
  return calc;
}

class _RateSheet extends StatefulWidget {
  const _RateSheet({required this.productId, required this.catId, required this.variantId});

  final String productId;
  final String catId;
  final String variantId;

  @override
  State<_RateSheet> createState() => _RateSheetState();
}

class _RateSheetState extends State<_RateSheet> {
  final _special = TextEditingController();
  final _listPrice = TextEditingController();
  bool _specialBad = false;
  bool _listBad = false;
  String? _shownFor;

  /// Fills the boxes when the sheet opens, and again after the rate, customer or list changes.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = context.store;
    final book = store.book;
    final p = book.productById(widget.productId);
    if (p == null) return;
    final listId = store.ui.list;
    final c = book.customerById(store.ui.cust);
    final special = c == null ? null : book.specialOf(c, p.id, widget.variantId, listId);
    final price = book.priceVal(p, listId, widget.variantId);
    final key = '${c?.id}|$listId|$special|$price';
    if (_shownFor == key) return;
    _shownFor = key;
    _special.text = paiseForInput(special);
    _listPrice.text = paiseForInput(price);
    _specialBad = false;
    _listBad = false;
  }

  @override
  void dispose() {
    _special.dispose();
    _listPrice.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final book = store.book;
    final t = context.t;
    final pal = context.pal;
    final p = book.productById(widget.productId);
    final cat = book.catById(widget.catId);
    final v = cat?.variant(widget.variantId);
    if (p == null || cat == null || v == null) return const SizedBox(height: 120);

    final listId = store.ui.list;
    final list = book.listById(listId);
    final c = book.customerById(store.ui.cust);
    final ri = book.rateInfo(c, p, v.id, listId);
    final rate = ri.rate;
    final special = c == null ? null : book.specialOf(c, p.id, v.id, listId);

    final gst = book.gstOf(rate, listId);
    final kg = p.kg;
    final perKg = rate != null && kg != null && kg > 0 ? (rate / kg / 100).round() * 100 : null;
    final disc = c == null ? null : parseDisc(c.disc);
    final hasDisc = disc != null && !disc.error;
    final title = cat.variants.length == 1 ? fmtSize(p.size) : '${fmtSize(p.size)} · ${v.name}';
    final customers = [...book.customers]..sort((a, b) => compareNames(a.name, b.name));
    final fallbackPrice = ri.fallback ? ri.list : null;

    String message() => rateMessage(book, c, p, cat, v, listId, t);

    void saveSpecial({required bool remove}) {
      if (c == null) return;
      final n = remove ? null : parseNum(_special.text);
      if (n != null && (n.isNaN || n < 0)) {
        setState(() => _specialBad = true);
        showToast(context, t.tBadNumber, error: true);
        return;
      }
      store.setSpecial(c.id, listId, p.id, v.id, n == null ? null : toPaise(n));
      showToast(context, n == null ? t.tSpRemoved : t.tSpSaved);
    }

    void saveListPrice() {
      final n = parseNum(_listPrice.text);
      if (n != null && (n.isNaN || n < 0)) {
        setState(() => _listBad = true);
        showToast(context, t.tBadNumber, error: true);
        return;
      }
      store.setListPrice(p.id, listId, v.id, n == null ? null : toPaise(n));
      showToast(context, t.tPriceSaved);
    }

    Future<void> whatsapp() async {
      final url = 'https://wa.me/${waNumber(c?.phone ?? '')}?text=${Uri.encodeComponent(message())}';
      final ok = await context.device.openUrl(url);
      if (!ok && context.mounted) showToast(context, t.tNoWhatsapp, error: true);
    }

    Future<void> copy() async {
      await context.device.copyText(message());
      if (context.mounted) showToast(context, t.tCopied);
    }

    return SheetFrame(
      title: title,
      kicker: cat.name,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: pal.surface2,
            border: Border.all(color: pal.line),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(
                c == null ? '${t.listPriceName} · ${t.custList(list.name)}' : c.name,
                style: display(14, FontWeight.w700, c == null ? pal.muted : pal.text, height: 1.3),
              ),
              Wrap(
                spacing: 10,
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [
                  Text(
                    fmtRs(rate),
                    style: display(42, FontWeight.w800, ri.basis == Basis.special ? pal.goldInk : pal.text, height: 1.1),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(t.ratePerBox, style: body(14, pal.muted, weight: FontWeight.w600, height: 1.2)),
                  ),
                ],
              ),
              Text(rateCalc(book, ri, c, list, t), style: body(13.5, pal.muted)),
              const SizedBox(height: 2),
              Wrap(
                spacing: 14,
                runSpacing: 4,
                children: [
                  if (p.pcs != null) Text(t.pcsPerBox('${p.pcs}'), style: body(13, pal.muted)),
                  if (kg != null) Text(t.kgPerBox(fmtKg(kg)), style: body(13, pal.muted)),
                  if (perKg != null) Text(t.perKg(fmtRs(perKg)), style: body(13, pal.muted)),
                  if (gst != null)
                    Text(t.withGst(fmtDec(list.gst), fmtRs(gst)), style: body(13, pal.text, weight: FontWeight.w700)),
                ],
              ),
            ],
          ),
        ),
        BtnRow(
          children: [
            AppButton(label: t.copyRate, icon: Icons.copy_rounded, onPressed: rate == null ? null : copy),
            AppButton(label: t.whatsapp, icon: Icons.chat_rounded, kind: BtnKind.wa, onPressed: rate == null ? null : whatsapp),
          ],
        ),
        if (c != null)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: pal.surface,
              border: Border.all(color: pal.line),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                Field(
                  label: t.spTitle(c.name),
                  child: AppInput(
                    controller: _special,
                    money: true,
                    bad: _specialBad,
                    hint: t.spPh,
                    semanticLabel: t.spAria,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) {
                      if (_specialBad) setState(() => _specialBad = false);
                    },
                    onSubmitted: (_) => saveSpecial(remove: false),
                  ),
                ),
                BtnRow(
                  children: [
                    AppButton(
                      label: special != null ? t.update : t.save,
                      kind: BtnKind.primary,
                      onPressed: () => saveSpecial(remove: false),
                    ),
                    if (special != null) AppButton(label: t.remove, onPressed: () => saveSpecial(remove: true)),
                  ],
                ),
                Text(hasDisc ? t.spNoteDisc(discLabel(c.disc, t), list.name) : t.spNoteNodisc(list.name), style: body(12.5, pal.muted)),
              ],
            ),
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (customers.isNotEmpty)
              Disclose(
                title: '${t.everyRate} (${customers.length})',
                child: ListBox(
                  children: [
                    for (final cu in customers)
                      _EveryRow(
                        customer: cu,
                        ri: book.rateInfo(cu, p, v.id, cu.list),
                        current: c != null && cu.id == c.id,
                        onTap: () {
                          Navigator.of(context).pop();
                          store.pickRatesCustomer(cu.id);
                        },
                      ),
                  ],
                ),
              ),
            Disclose(
              title: t.changeListPrice,
              child: Field(
                label: t.listPriceIn(list.name),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    AppInput(
                      controller: _listPrice,
                      money: true,
                      bad: _listBad,
                      hint: fallbackPrice == null ? null : paiseForInput(fallbackPrice),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) {
                        if (_listBad) setState(() => _listBad = false);
                      },
                      onSubmitted: (_) => saveListPrice(),
                    ),
                    AppButton(label: t.save, kind: BtnKind.primary, onPressed: saveListPrice),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _EveryRow extends StatelessWidget {
  const _EveryRow({required this.customer, required this.ri, required this.current, required this.onTap});

  final Customer customer;
  final RateInfo ri;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final t = context.t;
    final book = context.store.book;
    final list = book.lists.length > 1 ? ' · ${t.custList(book.listById(customer.list).name)}' : '';
    return ListRow(
      name: customer.name,
      sub: '${custSummary(book, customer, t)}$list',
      current: current,
      onTap: onTap,
      trailing: Text(
        fmtRs(ri.rate),
        style: display(17, FontWeight.w800, ri.basis == Basis.special ? pal.goldInk : pal.text, height: 1),
      ),
    );
  }
}
