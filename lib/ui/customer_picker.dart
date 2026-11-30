import 'package:flutter/material.dart';

import '../logic/format.dart';
import '../logic/labels.dart';
import '../model/book.dart';
import 'customer_editor.dart';
import 'widgets.dart';

/// The sheet for picking a customer, with search and recently picked customers.
/// [onPick] gets null for "List price" (no customer).
Future<void> openCustomerPicker(BuildContext context, {required String? current, required ValueChanged<String?> onPick}) {
  return showSheet<void>(context, (_) => _Picker(current: current, onPick: onPick));
}

class _Picker extends StatefulWidget {
  const _Picker({required this.current, required this.onPick});

  final String? current;
  final ValueChanged<String?> onPick;

  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _pick(String? id) {
    Navigator.of(context).pop();
    widget.onPick(id);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final book = store.book;
    final t = context.t;
    final q = _search.text.trim().toLowerCase();
    final all = [...book.customers]..sort((a, b) => compareNames(a.name, b.name));
    bool matches(Customer c) => q.isEmpty || [c.name, c.phone, c.note].any((s) => s.toLowerCase().contains(q));

    ListRow row(Customer c) {
      final list = book.lists.length > 1 ? ' · ${t.custList(book.listById(c.list).name)}' : '';
      return ListRow(
        name: c.name,
        sub: '${custSummary(book, c, t)}$list',
        current: c.id == widget.current,
        trailing: c.example ? Tag(t.example) : null,
        onTap: () => _pick(c.id),
      );
    }

    final recent = q.isEmpty ? (all.where((c) => c.lastUsed > 0).toList()..sort((a, b) => b.lastUsed.compareTo(a.lastUsed))).take(4).toList() : <Customer>[];
    final rows = all.where(matches).toList();

    return SheetFrame(
      title: t.pickCustomer,
      children: [
        SearchBox(controller: _search, hint: t.searchCustPh, clearLabel: t.searchClear, onChanged: (_) => setState(() {})),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (q.isEmpty)
              ListBox(
                children: [
                  ListRow(name: t.listPriceName, sub: t.useListPrice, current: widget.current == null, onTap: () => _pick(null)),
                ],
              ),
            if (recent.isNotEmpty && all.length > 5) ...[
              SectionLabel(t.recent),
              ListBox(children: [for (final c in recent) row(c)]),
            ],
            if (rows.isNotEmpty) ...[
              SectionLabel(t.allCustomers),
              ListBox(children: [for (final c in rows) row(c)]),
            ] else if (q.isNotEmpty) ...[
              const SizedBox(height: 12),
              EmptyBox(text: t.noCustMatch(_search.text.trim())),
            ] else ...[
              const SizedBox(height: 12),
              EmptyBox(
                text: t.noCustomersYet,
                button: AppButton(
                  label: t.addCustomer,
                  icon: Icons.add_rounded,
                  small: true,
                  onPressed: () {
                    final nav = Navigator.of(context);
                    nav.pop();
                    openCustomerEditor(nav.context);
                  },
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
