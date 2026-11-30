import 'dart:convert';

import 'package:flutter/material.dart';

import '../logic/format.dart';
import '../logic/rates.dart';
import '../model/book.dart';
import 'theme.dart';
import 'widgets.dart';

/// Opens the customer editor; a new customer when [id] is null.
Future<void> openCustomerEditor(BuildContext context, {String? id}) {
  return Navigator.of(context).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => CustomerEditor(id: id)));
}

class CustomerEditor extends StatefulWidget {
  const CustomerEditor({super.key, this.id});

  final String? id;

  @override
  State<CustomerEditor> createState() => _CustomerEditorState();
}

class _CustomerEditorState extends State<CustomerEditor> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _note = TextEditingController();
  final _disc = TextEditingController();
  final _spRate = TextEditingController();

  late Customer _d;
  late String _initial;
  bool _existing = false;
  bool _ready = false;
  bool _nameErr = false;
  bool _discErr = false;
  bool _spRateBad = false;
  bool _allowClose = false;

  // The "add special rate" form.
  String _spCat = '';
  String _spProduct = '';
  String _spVariant = '';
  String _spList = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    final store = context.storeNow;
    final book = store.book;
    final existing = book.customerById(widget.id);
    _existing = existing != null;
    _d = existing?.copy() ?? Customer(id: store.newId('cust'), name: '', list: book.lists.first.id);
    _initial = jsonEncode(_d.toJson());
    _name.text = _d.name;
    _phone.text = _d.phone;
    _note.text = _d.note;
    _disc.text = _d.disc.value;
    _spCat = book.cats.isEmpty ? '' : book.cats.first.id;
    _spList = _d.list;
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _note, _disc, _spRate]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _dirty => jsonEncode(_d.toJson()) != _initial;

  bool _save() {
    _d.name = _name.text.trim();
    final pd = parseDisc(_d.disc);
    setState(() {
      _nameErr = _d.name.isEmpty;
      _discErr = pd != null && pd.error;
    });
    if (_nameErr || _discErr) return false;
    context.storeNow.saveCustomer(_d);
    return true;
  }

  void _close(String? toast) {
    _allowClose = true;
    final nav = Navigator.of(context);
    nav.pop();
    if (toast != null) showToast(nav.context, toast);
  }

  Future<void> _askDiscard() async {
    final t = context.t;
    final ok = await confirmBox(context, text: t.discardConfirm, ok: t.peDiscard, cancel: t.keepEditing, danger: true);
    if (ok && mounted) _close(null);
  }

  /// A sample item and what it costs this customer, to show what the discount does.
  String _example() {
    final book = context.storeNow.book;
    final pd = parseDisc(_d.disc);
    if (pd == null || pd.error) return '';
    for (final cat in book.cats) {
      final prods = book.productsOf(cat.id);
      if (prods.isEmpty) continue;
      final p = prods[prods.length > 3 ? 3 : prods.length - 1];
      for (final v in cat.variants) {
        final from = book.effPrice(p, _d.list, v.id).value;
        if (from == null) continue;
        final probe = Customer(id: '', name: '', list: _d.list, disc: _d.disc);
        final to = book.rateInfo(probe, p, v.id, _d.list).rate;
        return context.t.discExample(itemName(cat, p, v), fmtRs(from), fmtRs(to));
      }
    }
    return '';
  }

  void _addSpecial() {
    final t = context.t;
    final book = context.storeNow.book;
    if (_spProduct.isEmpty) {
      showToast(context, t.spPickSize, error: true);
      return;
    }
    final n = parseNum(_spRate.text);
    if (n == null || n.isNaN || n < 0) {
      setState(() => _spRateBad = true);
      showToast(context, t.tBadNumber, error: true);
      return;
    }
    final cat = book.catById(_spCat) ?? book.cats.first;
    final vid = cat.variant(_spVariant) == null ? cat.variants.first.id : _spVariant;
    setState(() {
      _d.special.putIfAbsent(_spList, () => {})[keyOf(_spProduct, vid)] = toPaise(n);
      _spProduct = '';
      _spRate.clear();
      _spRateBad = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final book = store.book;
    final t = context.t;
    final pal = context.pal;
    final title = _existing ? t.custTitleEdit : t.custTitleNew;

    return StatusBarIcons(
      light: pal.dark,
      child: PopScope(
        canPop: _allowClose || !_dirty,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _askDiscard();
        },
        child: Scaffold(
          backgroundColor: pal.surface,
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SheetHead(title: title),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    children: [
                      Field(
                        label: t.fName,
                        error: _nameErr ? t.nameNeeded : null,
                        child: AppInput(
                          controller: _name,
                          hint: t.fNamePh,
                          autofocus: !_existing,
                          bad: _nameErr,
                          onChanged: (v) => setState(() {
                            _d.name = v;
                            if (v.trim().isNotEmpty) _nameErr = false;
                          }),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Grid2(
                        children: [
                          Field(
                            label: t.fPhone,
                            child: AppInput(
                              controller: _phone,
                              hint: t.fPhonePh,
                              keyboardType: TextInputType.phone,
                              onChanged: (v) => setState(() => _d.phone = v),
                            ),
                          ),
                          Field(
                            label: t.fNote,
                            child: AppInput(controller: _note, hint: t.fNotePh, onChanged: (v) => setState(() => _d.note = v)),
                          ),
                        ],
                      ),
                      if (book.lists.length > 1) ...[
                        const SizedBox(height: 16),
                        Field(
                          label: t.fList,
                          child: Seg<String>(
                            full: true,
                            options: [for (final l in book.lists) (l.id, l.name)],
                            value: _d.list,
                            onChanged: (v) => setState(() {
                              _d.list = v;
                              _spList = v;
                            }),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      _discountBlock(),
                      const SizedBox(height: 16),
                      _specialBlock(book),
                      if (_existing) ...[
                        const SizedBox(height: 16),
                        BtnRow(
                          children: [
                            AppButton(label: t.seeRates, onPressed: () => _goTo(rates: true)),
                            AppButton(label: t.makeList, icon: Icons.description_outlined, onPressed: () => _goTo(rates: false)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        AppButton(label: t.deleteCustomer, icon: Icons.delete_outline_rounded, kind: BtnKind.danger, onPressed: _delete),
                      ],
                    ],
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: pal.surface,
                    border: Border(top: BorderSide(color: pal.lineSoft)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    child: Row(
                      spacing: 10,
                      children: [
                        AppButton(label: t.cancel, onPressed: () => Navigator.of(context).maybePop()),
                        Expanded(
                          child: AppButton(
                            label: t.save,
                            kind: BtnKind.primary,
                            onPressed: () {
                              if (_save()) _close(t.tCustSaved);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _discountBlock() {
    final t = context.t;
    final pal = context.pal;
    final amt = _d.disc.isAmount;
    final up = _d.disc.up;
    final help = up ? (amt ? t.upHelpAmt : t.upHelpPct) : (amt ? t.discHelpAmt : t.discHelpPct);
    final bad = up ? (amt ? t.upBadAmt : t.upBad) : (amt ? t.discBadAmt : t.discBad);
    final hint = amt ? t.discAmtPh : (up ? t.upPctPh : t.discPctPh);
    final example = _example();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Text(t.fDisc, style: body(13, pal.muted, weight: FontWeight.w600, height: 1.2)),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Seg<bool>(
              options: [(false, t.dirDown), (true, t.dirUp)],
              value: up,
              onChanged: (v) {
                if (v == up) return;
                setState(() {
                  _d.disc = Discount(type: _d.disc.type, value: _d.disc.value, up: v);
                  final pd = parseDisc(_d.disc);
                  _discErr = pd != null && pd.error;
                });
              },
            ),
            Seg<String>(
              options: [('pct', '%'), ('amt', t.unitAmt)],
              value: _d.disc.type,
              onChanged: (v) {
                if (v == _d.disc.type) return;
                setState(() {
                  _d.disc = Discount(type: v, value: '', up: up);
                  _disc.clear();
                  _discErr = false;
                });
              },
            ),
          ],
        ),
        AppInput(
          controller: _disc,
          hint: hint,
          bad: _discErr,
          keyboardType: amt ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.phone,
          semanticLabel: t.fDisc,
          onChanged: (v) => setState(() {
            _d.disc.value = v;
            final pd = parseDisc(_d.disc);
            _discErr = pd != null && pd.error;
          }),
        ),
        Text(help, style: body(12.5, pal.muted)),
        if (example.isNotEmpty) Text(example, style: body(13, pal.ok)),
        if (_discErr) Text(bad, style: body(13, pal.danger)),
      ],
    );
  }

  Widget _specialBlock(Book book) {
    final t = context.t;
    final pal = context.pal;
    final rows = <Widget>[];
    for (final l in book.lists) {
      final specials = _d.special[l.id];
      if (specials == null) continue;
      for (final e in specials.entries) {
        final parts = e.key.split('|');
        if (parts.length != 2) continue;
        final p = book.productById(parts[0]);
        final cat = p == null ? null : book.catById(p.cat);
        final v = cat?.variant(parts[1]);
        if (p == null || cat == null || v == null) continue;
        final short = cat.variants.length == 1 ? fmtSize(p.size) : '${fmtSize(p.size)} ${v.name}';
        rows.add(
          ListRow(
            name: short,
            sub: '${cat.name} · ${t.custList(l.name)} ${fmtRs(book.priceVal(p, l.id, v.id))}',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(fmtRs(e.value), style: display(17, FontWeight.w800, pal.goldInk, height: 1)),
                IconButton(
                  tooltip: '${t.remove} ${itemName(cat, p, v)}',
                  icon: Icon(Icons.close_rounded, color: pal.muted, size: 20),
                  onPressed: () => setState(() => specials.remove(e.key)),
                ),
              ],
            ),
          ),
        );
      }
    }

    final cat = book.catById(_spCat) ?? (book.cats.isEmpty ? null : book.cats.first);
    final prods = cat == null ? <Product>[] : book.productsOf(cat.id);
    if (_spProduct.isNotEmpty && !prods.any((p) => p.id == _spProduct)) _spProduct = '';
    if (cat != null && cat.variant(_spVariant) == null && cat.variants.isNotEmpty) _spVariant = cat.variants.first.id;
    final selected = book.productById(_spProduct);
    final selectedVariant = cat?.variant(_spVariant);
    final hint = selected != null && cat != null && selectedVariant != null
        ? '${itemName(cat, selected, selectedVariant)}: ${t.custList(book.listById(_spList).name)} ${fmtRs(book.priceVal(selected, _spList, selectedVariant.id))}'
        : t.spPickSize;

    return CardBox(
      title: t.spSection,
      children: [
        if (rows.isNotEmpty) ListBox(children: rows) else Text(t.spNone, style: body(13, pal.muted)),
        Disclose(
          title: t.spAdd,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Grid2(
                children: [
                  if (book.cats.length > 1)
                    Field(
                      label: t.fItem,
                      child: AppDropdown(
                        value: _spCat,
                        items: [for (final c in book.cats) (c.id, c.name)],
                        onChanged: (v) => setState(() {
                          _spCat = v;
                          _spProduct = '';
                          _spVariant = '';
                        }),
                      ),
                    ),
                  Field(
                    label: t.fSize,
                    child: AppDropdown(
                      value: _spProduct,
                      items: [('', '—'), for (final p in prods) (p.id, fmtSize(p.size))],
                      onChanged: (v) => setState(() => _spProduct = v),
                    ),
                  ),
                  if (cat != null && cat.variants.length > 1)
                    Field(
                      label: t.fFinish,
                      child: AppDropdown(
                        value: _spVariant,
                        items: [for (final v in cat.variants) (v.id, v.name)],
                        onChanged: (v) => setState(() => _spVariant = v),
                      ),
                    ),
                  if (book.lists.length > 1)
                    Field(
                      label: t.fList,
                      child: AppDropdown(
                        value: _spList,
                        items: [for (final l in book.lists) (l.id, l.name)],
                        onChanged: (v) => setState(() => _spList = v),
                      ),
                    ),
                  Field(
                    label: t.fRate,
                    child: AppInput(
                      controller: _spRate,
                      money: true,
                      hint: t.spPh,
                      bad: _spRateBad,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) {
                        if (_spRateBad) setState(() => _spRateBad = false);
                      },
                    ),
                  ),
                ],
              ),
              Text(hint, style: body(12.5, pal.muted)),
              AppButton(label: t.add, icon: Icons.add_rounded, onPressed: _addSpecial),
            ],
          ),
        ),
      ],
    );
  }

  void _goTo({required bool rates}) {
    if (_dirty && !_save()) return;
    final store = context.storeNow;
    final id = _d.id;
    if (rates) {
      store.pickRatesCustomer(id);
      store.setTab('rates');
    } else {
      store.pickShareCustomer(id);
      store.updateShare((o) => o.showName = true);
      store.setTab('share');
    }
    _close(null);
  }

  Future<void> _delete() async {
    final t = context.t;
    final ok = await confirmBox(context, text: t.confirmDeleteCust(_d.name), ok: t.delete, danger: true);
    if (!ok || !mounted) return;
    context.storeNow.deleteCustomer(_d.id);
    _close(t.tCustDeleted);
  }
}
