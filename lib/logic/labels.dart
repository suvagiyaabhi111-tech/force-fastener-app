// Short texts built from the data: discount labels, customer summaries, messages.

import '../data/ui_prefs.dart';
import '../l10n/app_localizations.dart';
import '../model/book.dart';
import 'format.dart';
import 'rates.dart';
import 'search.dart';

/// "5+2% off", "₹10 more per box", "No discount".
String discLabel(Discount disc, L10n t) {
  final d = parseDisc(disc);
  if (d == null || d.error) return t.noDisc;
  if (d.isAmount) return d.up ? t.upAmtShort(fmtNum(d.amount)) : t.discAmtShort(fmtNum(d.amount));
  final p = d.parts.map((x) => fmtDec(x)).join('+');
  return d.up ? t.upPctShort(p) : t.discPctShort(p);
}

String spCount(L10n t, int n) => n == 1 ? t.spCountOne : t.spCount('$n');
String custCount(L10n t, int n) => n == 1 ? t.custCountOne : t.custCount('$n');
String pageCount(L10n t, int n) => n == 1 ? t.pageCountOne : t.pageCount('$n');
String changeCount(L10n t, int n) => n == 1 ? t.peChangesOne : t.peChanges('$n');

/// "5% off · 1 special rate".
String custSummary(Book book, Customer c, L10n t) {
  final parts = [discLabel(c.disc, t)];
  final n = book.specialCount(c);
  if (n > 0) parts.add(spCount(t, n));
  return parts.join(' · ');
}

/// The message for one rate, for WhatsApp or copying.
String rateMessage(Book book, Customer? c, Product p, ProductCategory cat, Variant v, String listId, L10n t) {
  final ri = book.rateInfo(c, p, v.id, listId);
  final list = book.listById(listId);
  final lines = [
    book.settings.bizName,
    itemName(cat, p, v),
    t.msgPerBox(fmtRs(ri.rate), p.pcs == null ? '—' : '${p.pcs}'),
  ];
  if (list.gst != 0) lines.add(t.msgGst(fmtDec(list.gst)));
  lines.add(t.msgAsOf(fmtIsoDate(book.settings.listDate, t.localeName, long: false)));
  return lines.join('\n');
}

/// The categories, types and sizes a price list holds.
List<CatView> shareSelection(Book book, ShareOptions sh) {
  final out = <CatView>[];
  final pick = sh.picking;
  for (final cat in book.cats) {
    if (pick && sh.offCats.contains(cat.id)) continue;
    final vOff = pick ? (sh.offVars[cat.id] ?? const <String>{}) : const <String>{};
    final variants = cat.variants.where((v) => !vOff.contains(v.id)).toList();
    final prods = book.productsOf(cat.id).where((p) => !(pick && sh.offSizes.contains(p.id))).toList();
    if (variants.isNotEmpty && prods.isNotEmpty) out.add(CatView(cat, variants, prods));
  }
  return out;
}

/// The price list as a WhatsApp message.
String buildMessage(Book book, ShareOptions o, L10n t) {
  final cust = book.customerById(o.cust);
  final list = book.listById(o.list);
  final lang = t.localeName;
  final lines = <String>['*${book.settings.bizName.toUpperCase()}* · ${t.msgTitle}'];
  if (cust != null && o.showName) lines.add(t.msgFor(cust.name));
  lines.add(t.msgAsOf(fmtIsoDate(book.settings.listDate, lang)));
  var unit = t.msgUnit;
  if (list.gst != 0) unit += ' · ${t.plGst(fmtDec(list.gst))}';
  lines.add(unit);
  for (final view in shareSelection(book, o)) {
    final single = view.cat.variants.length == 1;
    lines.add('');
    lines.add('*${view.cat.name}*${single ? '' : ' (${view.variants.map((v) => v.name).join(' / ')})'}');
    for (final p in view.prods) {
      final rates = view.variants
          .map((v) {
            final ri = book.rateInfo(cust, p, v.id, o.list);
            return ri.rate == null ? '—' : '₹${fmtNum(ri.rate!)}';
          })
          .join(' / ');
      lines.add('${fmtSize(p.size)} · ${t.msgPcs(p.pcs == null ? '—' : '${p.pcs}')}: $rates');
    }
  }
  final s = book.settings;
  if (s.contact.isNotEmpty || s.footer.isNotEmpty) lines.add('');
  if (s.contact.isNotEmpty) lines.add(s.contact);
  if (s.footer.isNotEmpty) lines.add(s.footer);
  return lines.join('\n');
}

/// File name without extension: "Force-Fastener-price-list-Patel-Hardware-2026-12-01".
String fileBase(Book book, ShareOptions o) {
  final parts = ['Force Fastener', 'price list'];
  final cust = book.customerById(o.cust);
  if (cust != null && o.showName) parts.add(cust.name);
  if (book.lists.length > 1 && o.list != book.lists.first.id) parts.add(book.listById(o.list).name);
  parts.add(book.settings.listDate.isEmpty ? isoDate(DateTime.now()) : book.settings.listDate);
  return parts
      .join(' ')
      .replaceAll(RegExp(r'[^\w઀-૿-]+'), '-')
      .replaceAll(RegExp('-+'), '-')
      .replaceAll(RegExp(r'^-|-$'), '');
}
