import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../logic/format.dart';
import '../logic/labels.dart';
import '../logic/rates.dart';
import '../platform/device.dart';
import '../pricelist/export.dart';
import '../pricelist/layout.dart';
import '../pricelist/painter.dart';
import 'customer_picker.dart';
import 'theme.dart';
import 'widgets.dart';

/// Price list: for whom, which list, what to include, PDF / picture / WhatsApp message, and language.
class ShareTab extends StatefulWidget {
  const ShareTab({super.key});

  @override
  State<ShareTab> createState() => _ShareTabState();
}

class _ShareTabState extends State<ShareTab> {
  ui.Image? _mark;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    loadMark().then((m) {
      if (mounted) setState(() => _mark = m);
    });
  }

  Future<void> _deliver({required bool save}) async {
    final store = context.storeNow;
    final device = context.device;
    final t = context.t;
    final sh = store.ui.share;
    setState(() => _busy = true);
    try {
      final mark = await loadMark();
      final doc = PriceListDoc(store.book, sh, mark: mark);
      final files = await exportPriceList(doc, pdf: sh.fmt == 'pdf', baseName: fileBase(store.book, sh));
      if (save) {
        var saved = SaveResult.cancelled;
        for (final f in files) {
          final r = await device.save(f);
          if (r == SaveResult.cancelled) break;
          saved = r;
        }
        if (mounted && saved != SaveResult.cancelled) {
          showToast(context, saved == SaveResult.downloads ? t.tDownloaded : t.tSavedFile);
        }
      } else {
        await device.share(files);
      }
    } catch (_) {
      if (mounted) showToast(context, save ? t.tSaveFail : t.tShareFail, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copy(String text) async {
    final t = context.t;
    await context.device.copyText(text);
    if (mounted) showToast(context, t.tCopied);
  }

  Future<void> _whatsapp(String text, String phone) async {
    final t = context.t;
    final ok = await context.device.openUrl('https://wa.me/${waNumber(phone)}?text=${Uri.encodeComponent(text)}');
    if (!ok && mounted) showToast(context, t.tNoWhatsapp, error: true);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final book = store.book;
    final t = context.t;
    final pal = context.pal;
    final sh = store.ui.share;
    final c = book.customerById(sh.cust);
    final doc = PriceListDoc(book, sh, mark: _mark);
    final nothing = doc.isEmpty;
    final message = sh.fmt == 'text' && !nothing ? buildMessage(book, sh, doc.t) : '';

    Widget actions;
    if (sh.fmt == 'text') {
      actions = BtnRow(
        children: [
          AppButton(label: t.copyText, icon: Icons.copy_rounded, onPressed: nothing ? null : () => _copy(message)),
          AppButton(
            label: t.whatsapp,
            icon: Icons.chat_rounded,
            kind: BtnKind.wa,
            onPressed: nothing ? null : () => _whatsapp(message, c?.phone ?? ''),
          ),
        ],
      );
    } else {
      actions = BtnRow(
        children: [
          AppButton(
            label: _busy ? t.making : t.shareFile,
            icon: Icons.share_rounded,
            kind: BtnKind.primary,
            onPressed: nothing || _busy ? null : () => _deliver(save: false),
          ),
          AppButton(label: t.saveFile, icon: Icons.download_rounded, onPressed: nothing || _busy ? null : () => _deliver(save: true)),
        ],
      );
    }

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            children: [
              Text(t.tabShare, style: display(21, FontWeight.w800, pal.text)),
              const SizedBox(height: 14),
              CardBox(
                children: [
                  Field(
                    label: t.shareFor,
                    child: _PickButton(
                      name: c == null ? t.listPriceName : c.name,
                      sub: c == null ? t.useListPrice : custSummary(book, c, t),
                      none: c == null,
                      onTap: () => openCustomerPicker(context, current: sh.cust, onPick: store.pickShareCustomer),
                    ),
                  ),
                  if (book.lists.length > 1)
                    Field(
                      label: t.listLabel,
                      child: Seg<String>(
                        full: true,
                        options: [for (final l in book.lists) (l.id, l.name)],
                        value: sh.list,
                        onChanged: (v) => store.updateShare((o) => o.list = v),
                      ),
                    ),
                  Field(
                    label: t.shareInclude,
                    child: Seg<String>(
                      full: true,
                      options: [('all', t.incAll), ('pick', t.incPick)],
                      value: sh.mode,
                      onChanged: (v) => store.updateShare((o) => o.mode = v),
                    ),
                  ),
                  if (sh.picking)
                    for (final cat in book.cats) _PickCategory(catId: cat.id),
                  Field(
                    label: t.shareFormat,
                    child: Seg<String>(
                      full: true,
                      options: [('pdf', t.fmtPdf), ('image', t.fmtImage), ('text', t.fmtText)],
                      value: sh.fmt,
                      onChanged: (v) => store.updateShare((o) => o.fmt = v),
                    ),
                  ),
                  Field(
                    label: t.shareLang,
                    child: Seg<String>(
                      full: true,
                      options: const [('en', 'English'), ('gu', 'ગુજરાતી')],
                      value: sh.lang,
                      onChanged: (v) => store.updateShare((o) => o.lang = v),
                    ),
                  ),
                  if (c != null) CheckRow(label: t.optName, value: sh.showName, onChanged: (v) => store.updateShare((o) => o.showName = v)),
                ],
              ),
              const SizedBox(height: 14),
              _Preview(doc: doc, message: message),
            ],
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: pal.bg,
            border: Border(top: BorderSide(color: pal.line)),
          ),
          child: Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 10), child: actions),
        ),
      ],
    );
  }
}

/// The bordered button that shows who the price list is for.
class _PickButton extends StatelessWidget {
  const _PickButton({required this.name, required this.sub, required this.none, required this.onTap});

  final String name;
  final String sub;
  final bool none;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Material(
      color: pal.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(11),
        side: BorderSide(color: pal.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: display(17, FontWeight.w800, none ? pal.muted : pal.text, height: 1.3),
                    ),
                    Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: body(12.5, pal.muted, height: 1.3)),
                  ],
                ),
              ),
              Icon(Icons.expand_more_rounded, color: pal.muted, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

/// One category in "Choose": on or off, its types, and its sizes.
class _PickCategory extends StatelessWidget {
  const _PickCategory({required this.catId});

  final String catId;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final book = store.book;
    final t = context.t;
    final pal = context.pal;
    final cat = book.catById(catId);
    if (cat == null) return const SizedBox.shrink();
    final sh = store.ui.share;
    final on = !sh.offCats.contains(cat.id);
    final vOff = sh.offVars[cat.id] ?? const <String>{};
    final prods = book.productsOf(cat.id);

    void toggleVariant(String id) => store.updateShare((o) {
      final set = o.offVars.putIfAbsent(cat.id, () => <String>{});
      if (!set.remove(id)) set.add(id);
      if (set.isEmpty) o.offVars.remove(cat.id);
    });

    return Container(
      padding: const EdgeInsets.fromLTRB(6, 4, 12, 12),
      decoration: BoxDecoration(
        border: Border.all(color: pal.line),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          CheckRow(
            label: cat.name,
            bold: true,
            value: on,
            onChanged: (v) => store.updateShare((o) => v ? o.offCats.remove(cat.id) : o.offCats.add(cat.id)),
          ),
          if (on && cat.variants.length > 1)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Field(
                label: t.finishes,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final v in cat.variants)
                      ToggleChip(
                        label: v.name,
                        on: !vOff.contains(v.id),
                        leading: VariantMark(v, size: 14),
                        onTap: () => toggleVariant(v.id),
                      ),
                  ],
                ),
              ),
            ),
          if (on)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 6,
                children: [
                  Wrap(
                    spacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(t.sizes, style: body(13, pal.muted, weight: FontWeight.w600, height: 1.2)),
                      AppButton(
                        label: t.selectAll,
                        kind: BtnKind.ghost,
                        small: true,
                        onPressed: () => store.updateShare((o) => o.offSizes.removeAll(prods.map((p) => p.id))),
                      ),
                      AppButton(
                        label: t.selectNone,
                        kind: BtnKind.ghost,
                        small: true,
                        onPressed: () => store.updateShare((o) => o.offSizes.addAll(prods.map((p) => p.id))),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final p in prods)
                        ToggleChip(
                          label: fmtSize(p.size),
                          on: !sh.offSizes.contains(p.id),
                          onTap: () => store.updateShare((o) {
                            if (!o.offSizes.remove(p.id)) o.offSizes.add(p.id);
                          }),
                        ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The pages as they will look, or the message text.
class _Preview extends StatelessWidget {
  const _Preview({required this.doc, required this.message});

  final PriceListDoc doc;
  final String message;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final t = context.t;
    final gu = context.gu;
    final sh = doc.options;
    Widget content;
    if (doc.isEmpty) {
      content = Text(t.nothingSelected, style: body(13, pal.muted));
    } else if (sh.fmt == 'text') {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Text(caps(t.preview, gu), style: eyebrow(pal.muted, gu: gu)),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: pal.surface,
              border: Border.all(color: pal.line),
              borderRadius: BorderRadius.circular(10),
            ),
            child: SelectableText(message, style: body(13.5, pal.text, height: 1.5)),
          ),
        ],
      );
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: 10,
        children: [
          Text('${caps(t.preview, gu)} · ${pageCount(t, doc.pages.length)}', style: eyebrow(pal.muted, gu: gu)),
          for (var i = 0; i < doc.pages.length; i++)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Semantics(
                image: true,
                label: '${t.preview} ${i + 1}',
                child: Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFFFFF),
                    borderRadius: BorderRadius.all(Radius.circular(4)),
                    boxShadow: [
                      BoxShadow(color: Color(0x2E000000), blurRadius: 3, offset: Offset(0, 1)),
                      BoxShadow(color: Color(0x1F11233A), blurRadius: 24, offset: Offset(0, 8)),
                    ],
                  ),
                  child: AspectRatio(
                    aspectRatio: pageW / pageH,
                    child: RepaintBoundary(child: CustomPaint(painter: _PagePainter(doc, i))),
                  ),
                ),
              ),
            ),
        ],
      );
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: pal.surface2,
        border: Border.all(color: pal.line),
        borderRadius: BorderRadius.circular(14),
      ),
      child: content,
    );
  }
}

class _PagePainter extends CustomPainter {
  _PagePainter(this.doc, this.index);

  final PriceListDoc doc;
  final int index;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final s = size.width / pageW;
    canvas.scale(s, s);
    doc.paintPage(canvas, index);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PagePainter old) => old.doc != doc || old.index != index;
}
