import 'dart:convert';

import 'package:flutter/material.dart';

import '../logic/format.dart';
import '../logic/labels.dart';
import '../logic/rates.dart';
import '../model/book.dart';
import 'rates_tab.dart' show shortCat;
import 'theme.dart';
import 'widgets.dart';

/// Opens the price editor: every list price, sizes, and screw types, saved together.
Future<void> openPriceEditor(BuildContext context) {
  return Navigator.of(context).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => const PriceEditor()));
}

class PriceEditor extends StatefulWidget {
  const PriceEditor({super.key});

  @override
  State<PriceEditor> createState() => _PriceEditorState();
}

class _PriceEditorState extends State<PriceEditor> {
  late Book _orig;
  late List<Product> _products;
  late List<ProductCategory> _cats;
  late String _listId;
  String? _catId;
  bool _ready = false;
  bool _setDate = true;
  bool _allowClose = false;
  final Map<String, TextEditingController> _ctl = {};
  final List<TextEditingController> _retired = [];
  final Set<String> _bad = {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    final store = context.storeNow;
    _orig = store.book.copy();
    final draft = store.book.copy();
    _products = draft.products;
    _cats = draft.cats;
    _listId = store.ui.list;
    _catId = _cats.isEmpty ? null : _cats.first.id;
  }

  @override
  void dispose() {
    for (final c in [..._ctl.values, ..._retired]) {
      c.dispose();
    }
    super.dispose();
  }

  ProductCategory? _cat(String? id) {
    for (final c in _cats) {
      if (c.id == id) return c;
    }
    return null;
  }

  Product? _product(String id, List<Product> from) {
    for (final p in from) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Boxes are made again from the draft after sizes, types or many prices change.
  void _refreshBoxes() {
    _retired.addAll(_ctl.values);
    _ctl.clear();
    _bad.clear();
  }

  TextEditingController _box(String key, String text) => _ctl.putIfAbsent(key, () => TextEditingController(text: text));

  int _changes() {
    var n = 0;
    final before = {for (final p in _orig.products) p.id: p};
    final now = {for (final p in _products) p.id};
    for (final p in _products) {
      final o = before[p.id];
      if (o == null) {
        n++;
        continue;
      }
      if (o.size != p.size || o.pcs != p.pcs || o.kg != p.kg || o.cat != p.cat) n++;
      final cat = _cat(p.cat);
      if (cat == null) continue;
      for (final l in _orig.lists) {
        for (final v in cat.variants) {
          if (o.price[l.id]?[v.id] != p.price[l.id]?[v.id]) n++;
        }
      }
    }
    for (final o in _orig.products) {
      if (!now.contains(o.id)) n++;
    }
    if (jsonEncode([for (final c in _orig.cats) c.toJson()]) != jsonEncode([for (final c in _cats) c.toJson()])) n++;
    return n;
  }

  void _save() {
    final t = context.t;
    if (_bad.isNotEmpty) {
      showToast(context, t.tBadNumber, error: true);
      return;
    }
    final changed = _changes();
    context.storeNow.savePrices(_products, _cats, newDate: changed > 0 && _setDate);
    _allowClose = true;
    final nav = Navigator.of(context);
    nav.pop();
    showToast(nav.context, t.tPricesSaved);
  }

  Future<void> _askDiscard() async {
    final t = context.t;
    final ok = await confirmBox(context, text: t.discardConfirm, ok: t.peDiscard, cancel: t.keepEditing, danger: true);
    if (ok && mounted) {
      _allowClose = true;
      Navigator.of(context).pop();
    }
  }

  Future<void> _editSize(String? productId) async {
    final catId = _catId;
    if (catId == null) return;
    await showSheet<void>(
      context,
      (_) => _SizeSheet(catId: catId, catName: _cat(catId)?.name ?? '', productId: productId, products: _products),
    );
    if (mounted) setState(_refreshBoxes);
  }

  Future<void> _editCategory({required bool isNew}) async {
    final id = await showSheet<String>(context, (_) => _CategorySheet(catId: isNew ? null : _catId, cats: _cats, products: _products));
    if (!mounted) return;
    setState(() {
      if (id != null && id.isNotEmpty) _catId = id;
      if (_cat(_catId) == null) _catId = _cats.isEmpty ? null : _cats.first.id;
      _refreshBoxes();
    });
  }

  Future<void> _bulk() async {
    final catId = _catId;
    if (catId == null) return;
    final lists = context.storeNow.book.lists;
    await showSheet<void>(context, (_) => _BulkSheet(catId: catId, listId: _listId, cats: _cats, products: _products, lists: lists));
    if (mounted) setState(_refreshBoxes);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final lists = store.book.lists;
    final t = context.t;
    final pal = context.pal;
    final cat = _cat(_catId);
    final changes = _changes();
    final base = lists.first;
    final list = store.book.listById(_listId);

    return StatusBarIcons(
      light: pal.dark,
      child: PopScope(
        canPop: _allowClose || changes == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _askDiscard();
        },
        child: Scaffold(
          backgroundColor: pal.surface,
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SheetHead(title: t.peTitle),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    children: [
                      if (lists.length > 1) ...[
                        Field(
                          label: t.peList,
                          child: Seg<String>(
                            full: true,
                            options: [for (final l in lists) (l.id, l.name)],
                            value: _listId,
                            onChanged: (v) => setState(() => _listId = v),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          spacing: 8,
                          children: [
                            for (final c in _cats)
                              CatChip(label: shortCat(c.name), selected: c.id == _catId, onTap: () => setState(() => _catId = c.id)),
                            CatChip(label: t.peNewCat, icon: Icons.add_rounded, selected: false, onTap: () => _editCategory(isNew: true)),
                          ],
                        ),
                      ),
                      if (cat != null) ...[
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            AppButton(label: t.peBulk, small: true, onPressed: _bulk),
                            AppButton(
                              label: t.peEditCat,
                              icon: Icons.edit_rounded,
                              small: true,
                              onPressed: () => _editCategory(isNew: false),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _grid(cat, base.id),
                        const SizedBox(height: 12),
                        Text(
                          _listId == base.id ? t.peHint : '${t.peHint} ${t.peFbHelp(list.name, base.name)}',
                          style: body(12.5, pal.muted),
                        ),
                        const SizedBox(height: 12),
                        AppButton(label: t.peAddSize, icon: Icons.add_rounded, onPressed: () => _editSize(null)),
                      ],
                      const SizedBox(height: 8),
                      CheckRow(
                        label: t.peDateToday(fmtDate(DateTime.now(), store.ui.lang)),
                        value: _setDate,
                        onChanged: (v) => setState(() => _setDate = v),
                      ),
                    ],
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: pal.surface,
                    border: Border(top: BorderSide(color: pal.lineSoft)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 8,
                      children: [
                        Text(changes == 0 ? t.peNoChanges : changeCount(t, changes), style: body(13, pal.muted)),
                        Row(
                          spacing: 10,
                          children: [
                            Expanded(
                              child: AppButton(label: t.peDiscard, onPressed: () => Navigator.of(context).maybePop()),
                            ),
                            Expanded(
                              child: AppButton(label: t.peSave, kind: BtnKind.primary, onPressed: _save),
                            ),
                          ],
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

  Widget _grid(ProductCategory cat, String baseId) {
    final pal = context.pal;
    final t = context.t;
    final gu = context.gu;
    final before = {for (final p in _orig.products) p.id: p};
    final prods = sortProducts(_products.where((p) => p.cat == cat.id));
    final single = cat.variants.length == 1;
    const gap = 6.0;
    const sizeW = 66.0;
    const pcsW = 60.0;
    const minVariant = 58.0;

    Widget headLabel(String text, {bool center = true}) => Text(
      caps(text, gu),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: center ? TextAlign.center : TextAlign.start,
      style: eyebrow(pal.muted, gu: gu, size: 10, spacing: 0.5),
    );

    final rows = <Widget>[
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: gap,
        children: [
          SizedBox(width: sizeW, child: headLabel(t.colSize, center: false)),
          SizedBox(width: pcsW, child: headLabel(t.colPcs, center: false)),
          for (final v in cat.variants)
            Expanded(child: Column(spacing: 4, children: [VariantMark(v, size: 13), headLabel(single ? t.colRate : v.name)])),
        ],
      ),
    ];
    String? lastGauge;
    for (final p in prods) {
      final g = gaugeOf(p);
      if (lastGauge != null && g != lastGauge) {
        rows.add(Divider(height: 10, thickness: 1, color: pal.line));
      }
      lastGauge = g;
      final o = before[p.id];
      final pcsKey = 'pcs|${p.id}';
      final cells = <Widget>[
        SizedBox(
          width: sizeW,
          height: 44,
          child: Material(
            color: const Color(0x00000000),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9),
              side: BorderSide(color: pal.line),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _editSize(p.id),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(fmtSize(p.size), maxLines: 1, style: display(14, FontWeight.w800, pal.text, height: 1)),
                  ),
                ),
              ),
            ),
          ),
        ),
        SizedBox(
          width: pcsW,
          child: AppInput(
            controller: _box(pcsKey, p.pcs == null ? '' : '${p.pcs}'),
            numeric: true,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            dirty: o == null || o.pcs != p.pcs,
            bad: _bad.contains(pcsKey),
            semanticLabel: '${fmtSize(p.size)} ${t.fPcs}',
            onChanged: (text) {
              final n = parseNum(text);
              setState(() {
                if (n != null && (n.isNaN || n < 0)) {
                  _bad.add(pcsKey);
                  return;
                }
                _bad.remove(pcsKey);
                p.pcs = n?.round();
              });
            },
          ),
        ),
      ];
      for (final v in cat.variants) {
        final key = 'price|$_listId|${p.id}|${v.id}';
        final value = p.price[_listId]?[v.id];
        final fallback = value == null && _listId != baseId ? (p.price[baseId] ?? const <String, int>{})[v.id] : null;
        cells.add(
          Expanded(
            child: AppInput(
              controller: _box(key, paiseForInput(value)),
              numeric: true,
              textAlign: TextAlign.center,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              hint: fallback == null ? null : paiseForInput(fallback),
              dirty: o == null || o.price[_listId]?[v.id] != value,
              bad: _bad.contains(key),
              semanticLabel: itemName(cat, p, v),
              onChanged: (text) {
                final n = parseNum(text);
                setState(() {
                  if (n != null && (n.isNaN || n < 0)) {
                    _bad.add(key);
                    return;
                  }
                  _bad.remove(key);
                  final row = p.price.putIfAbsent(_listId, () => {});
                  if (n == null) {
                    row.remove(v.id);
                  } else {
                    row[v.id] = toPaise(n);
                  }
                });
              },
            ),
          ),
        );
      }
      rows.add(Row(spacing: gap, children: cells));
    }

    return LayoutBuilder(
      builder: (context, c) {
        final n = cat.variants.length;
        final need = sizeW + pcsW + n * minVariant + (n + 1) * gap;
        final grid = Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: rows);
        if (c.maxWidth >= need) return grid;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(width: need, child: grid),
        );
      },
    );
  }
}

// ---------------- one size ----------------

class _SizeSheet extends StatefulWidget {
  const _SizeSheet({required this.catId, required this.catName, required this.productId, required this.products});

  final String catId;
  final String catName;
  final String? productId;

  /// The editor's draft sizes; changed in place.
  final List<Product> products;

  @override
  State<_SizeSheet> createState() => _SizeSheetState();
}

class _SizeSheetState extends State<_SizeSheet> {
  Product? _p;
  final _size = TextEditingController();
  final _pcs = TextEditingController();
  final _kg = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final p in widget.products) {
      if (p.id == widget.productId) _p = p;
    }
    final p = _p;
    if (p != null) {
      _size.text = fmtSize(p.size);
      _pcs.text = p.pcs == null ? '' : '${p.pcs}';
      final kg = p.kg;
      _kg.text = kg == null ? '' : fmtKg(kg);
    }
  }

  @override
  void dispose() {
    _size.dispose();
    _pcs.dispose();
    _kg.dispose();
    super.dispose();
  }

  void _done() {
    final t = context.t;
    final size = normSize(_size.text);
    if (size.isEmpty) {
      setState(() => _error = t.sizeNeeded);
      return;
    }
    final clash = widget.products.any((x) => x.cat == widget.catId && normSize(x.size) == size && x.id != _p?.id);
    if (clash) {
      setState(() => _error = t.sizeExists(fmtSize(size)));
      return;
    }
    final pcs = parseNum(_pcs.text);
    final kg = parseNum(_kg.text.replaceAll(RegExp('[a-zA-Z]'), ''));
    final p =
        _p ??
        Product(
          id: context.storeNow.newId(widget.catId.length > 3 ? widget.catId.substring(0, 3) : widget.catId),
          cat: widget.catId,
          size: size,
        );
    p.size = size;
    p.pcs = pcs == null || pcs.isNaN || pcs < 0 ? null : pcs.round();
    p.kg = kg == null || kg.isNaN || kg <= 0 ? null : kg;
    if (_p == null) widget.products.add(p);
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final p = _p;
    if (p == null) return;
    final t = context.t;
    final ok = await confirmBox(context, text: t.confirmDeleteSize(fmtSize(p.size), widget.catName), ok: t.delete, danger: true);
    if (!ok || !mounted) return;
    widget.products.remove(p);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final p = _p;
    return SheetFrame(
      title: p == null ? t.sizeTitleNew : t.sizeTitleEdit(fmtSize(p.size)),
      kicker: widget.catName,
      footer: Row(
        spacing: 10,
        children: [
          AppButton(label: t.cancel, onPressed: () => Navigator.of(context).pop()),
          Expanded(
            child: AppButton(label: p == null ? t.add : t.done, kind: BtnKind.primary, onPressed: _done),
          ),
        ],
      ),
      children: [
        Field(
          label: t.fSize,
          error: _error,
          child: AppInput(controller: _size, hint: t.fSizePh, autofocus: p == null, bad: _error != null, onSubmitted: (_) => _done()),
        ),
        Grid2(
          children: [
            Field(
              label: t.fPcs,
              child: AppInput(controller: _pcs, keyboardType: TextInputType.number),
            ),
            Field(
              label: t.fKg,
              child: AppInput(controller: _kg, keyboardType: const TextInputType.numberWithOptions(decimal: true)),
            ),
          ],
        ),
        Text(t.fKgHelp, style: body(12.5, context.pal.muted)),
        if (p != null) AppButton(label: t.deleteSize, icon: Icons.delete_outline_rounded, kind: BtnKind.danger, onPressed: _delete),
      ],
    );
  }
}

// ---------------- a category and its types ----------------

class _CategorySheet extends StatefulWidget {
  const _CategorySheet({required this.catId, required this.cats, required this.products});

  final String? catId;

  /// The editor's draft; changed in place.
  final List<ProductCategory> cats;
  final List<Product> products;

  @override
  State<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends State<_CategorySheet> {
  ProductCategory? _cat;
  final _name = TextEditingController();
  final _newTypes = TextEditingController();
  final List<(String, TextEditingController)> _types = [];
  final List<TextEditingController> _removed = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final c in widget.cats) {
      if (c.id == widget.catId) _cat = c;
    }
    final cat = _cat;
    if (cat != null) {
      _name.text = cat.name;
      for (final v in cat.variants) {
        _types.add((v.id, TextEditingController(text: v.name)));
      }
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _newTypes.dispose();
    for (final (_, c) in _types) {
      c.dispose();
    }
    for (final c in _removed) {
      c.dispose();
    }
    super.dispose();
  }

  void _done() {
    final t = context.t;
    final store = context.storeNow;
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = t.catNameNeeded);
      return;
    }
    final cat = _cat;
    if (cat != null) {
      final vs = [for (final (id, c) in _types) Variant(id: id, name: c.text.trim().isEmpty ? t.newFinish : c.text.trim())];
      if (vs.isEmpty) {
        setState(() => _error = t.catNeedsFinish);
        return;
      }
      final keep = {for (final v in vs) v.id};
      cat.name = name;
      cat.variants = vs;
      for (final p in widget.products) {
        if (p.cat != cat.id) continue;
        for (final row in p.price.values) {
          row.removeWhere((vid, _) => !keep.contains(vid));
        }
      }
      Navigator.of(context).pop(cat.id);
      return;
    }
    final names = _newTypes.text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    final id = store.newId('cat');
    final variants = names.isEmpty
        ? [Variant(id: store.newId('v'), name: 'Rate')]
        : [for (var i = 0; i < names.length; i++) Variant(id: '${store.newId('v')}$i', name: names[i])];
    widget.cats.add(ProductCategory(id: id, name: name, variants: variants));
    Navigator.of(context).pop(id);
  }

  Future<void> _delete() async {
    final cat = _cat;
    if (cat == null) return;
    final t = context.t;
    final ok = await confirmBox(context, text: t.confirmDeleteCat(cat.name), ok: t.delete, danger: true);
    if (!ok || !mounted) return;
    widget.cats.remove(cat);
    widget.products.removeWhere((p) => p.cat == cat.id);
    Navigator.of(context).pop('');
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final pal = context.pal;
    final cat = _cat;
    return SheetFrame(
      title: cat == null ? t.catTitleNew : t.catTitleEdit,
      footer: Row(
        spacing: 10,
        children: [
          AppButton(label: t.cancel, onPressed: () => Navigator.of(context).pop()),
          Expanded(
            child: AppButton(label: cat == null ? t.add : t.done, kind: BtnKind.primary, onPressed: _done),
          ),
        ],
      ),
      children: [
        Field(
          label: t.fCatName,
          child: AppInput(controller: _name, autofocus: cat == null),
        ),
        if (cat != null)
          Field(
            label: t.fFinishList,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                for (var i = 0; i < _types.length; i++)
                  Row(
                    children: [
                      Expanded(
                        child: AppInput(controller: _types[i].$2, semanticLabel: '${t.fFinish} ${i + 1}'),
                      ),
                      IconButton(
                        tooltip: '${t.remove} ${_types[i].$2.text}',
                        icon: Icon(Icons.close_rounded, color: pal.muted, size: 20),
                        onPressed: _types.length < 2
                            ? null
                            : () => setState(() {
                                _removed.add(_types[i].$2);
                                _types.removeAt(i);
                              }),
                      ),
                    ],
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: AppButton(
                    label: t.addFinish,
                    icon: Icons.add_rounded,
                    small: true,
                    onPressed: () => setState(() => _types.add((context.storeNow.newId('v'), TextEditingController(text: t.newFinish)))),
                  ),
                ),
              ],
            ),
          )
        else
          Field(
            label: t.fFinishList,
            help: t.fFinishesHelp,
            child: AppInput(controller: _newTypes, hint: t.fFinishesPh),
          ),
        if (_error != null) Text(_error!, style: body(13, pal.danger)),
        if (cat != null) AppButton(label: t.deleteCat, icon: Icons.delete_outline_rounded, kind: BtnKind.danger, onPressed: _delete),
      ],
    );
  }
}

// ---------------- many prices at once ----------------

class _BulkSheet extends StatefulWidget {
  const _BulkSheet({required this.catId, required this.listId, required this.cats, required this.products, required this.lists});

  final String catId;
  final String listId;
  final List<ProductCategory> cats;

  /// The editor's draft prices; changed in place.
  final List<Product> products;
  final List<PriceList> lists;

  @override
  State<_BulkSheet> createState() => _BulkSheetState();
}

class _BulkSheetState extends State<_BulkSheet> {
  late final ProductCategory _cat = widget.cats.firstWhere((c) => c.id == widget.catId);
  late final Set<String> _lists = {widget.listId};
  late final Set<String> _vars = {for (final v in _cat.variants) v.id};
  String _mode = 'rs';
  final _amount = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  ({int n, String? ex, int noKg}) _compute({required bool apply}) {
    final amt = parseNum(_amount.text);
    if (amt == null || amt.isNaN || amt == 0) return (n: 0, ex: null, noKg: 0);
    var n = 0;
    String? ex;
    final noKg = <String>{};
    for (final p in sortProducts(widget.products.where((p) => p.cat == _cat.id))) {
      for (final l in widget.lists) {
        if (!_lists.contains(l.id)) continue;
        for (final v in _cat.variants) {
          if (!_vars.contains(v.id)) continue;
          final cur = p.price[l.id]?[v.id];
          if (cur == null) continue;
          final double next;
          if (_mode == 'pct') {
            next = cur * (1 + amt / 100);
          } else if (_mode == 'kg') {
            final kg = p.kg;
            if (kg == null) {
              noKg.add(p.id);
              continue;
            }
            next = cur + kg * amt * 100;
          } else {
            next = cur + amt * 100;
          }
          // New prices are rounded to ₹1.
          var rounded = double.parse((next / 100).toStringAsFixed(6)).round() * 100;
          if (rounded < 0) rounded = 0;
          if (rounded == cur) continue;
          n++;
          ex ??= '${itemName(_cat, p, v)}${widget.lists.length > 1 ? ' (${l.name})' : ''} ${fmtRs(cur)} → ${fmtRs(rounded)}';
          if (apply) p.price.putIfAbsent(l.id, () => {})[v.id] = rounded;
        }
      }
    }
    return (n: n, ex: ex, noKg: noKg.length);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final pal = context.pal;
    final hasKg = widget.products.any((p) => p.cat == _cat.id && p.kg != null);
    if (_mode == 'kg' && !hasKg) _mode = 'rs';
    final r = _compute(apply: false);
    var preview = r.n == 0 ? t.bulkNone : (r.n == 1 ? t.bulkPreviewOne(r.ex ?? '') : t.bulkPreview('${r.n}', r.ex ?? ''));
    if (r.n > 0 && r.noKg > 0) preview += ' ${t.bulkKgMissing('${r.noKg}')}';

    return SheetFrame(
      title: t.bulkTitle,
      kicker: _cat.name,
      footer: Row(
        spacing: 10,
        children: [
          AppButton(label: t.cancel, onPressed: () => Navigator.of(context).pop()),
          Expanded(
            child: AppButton(
              label: t.apply,
              kind: BtnKind.primary,
              onPressed: () {
                final done = _compute(apply: true);
                final nav = Navigator.of(context);
                nav.pop();
                if (done.n > 0) showToast(nav.context, t.tBulkApplied);
              },
            ),
          ),
        ],
      ),
      children: [
        if (widget.lists.length > 1)
          Field(
            label: t.bulkLists,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final l in widget.lists)
                  ToggleChip(
                    label: l.name,
                    on: _lists.contains(l.id),
                    onTap: () => setState(() {
                      if (!_lists.remove(l.id)) _lists.add(l.id);
                    }),
                  ),
              ],
            ),
          ),
        if (_cat.variants.length > 1)
          Field(
            label: t.bulkFinishes,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final v in _cat.variants)
                  ToggleChip(
                    label: v.name,
                    on: _vars.contains(v.id),
                    leading: VariantMark(v, size: 14),
                    onTap: () => setState(() {
                      if (!_vars.remove(v.id)) _vars.add(v.id);
                    }),
                  ),
              ],
            ),
          ),
        Field(
          label: t.bulkBy,
          child: Seg<String>(
            full: true,
            options: [('rs', t.byRs), ('pct', t.byPct), if (hasKg) ('kg', t.byKg)],
            value: _mode,
            onChanged: (v) => setState(() => _mode = v),
          ),
        ),
        Field(
          label: t.bulkAmount,
          help: t.bulkAmountHelp,
          child: AppInput(
            controller: _amount,
            hint: _mode == 'pct' ? '3' : '5',
            keyboardType: const TextInputType.numberWithOptions(signed: true, decimal: true),
            onChanged: (_) => setState(() {}),
          ),
        ),
        Text(preview, style: body(13, pal.ok)),
      ],
    );
  }
}
