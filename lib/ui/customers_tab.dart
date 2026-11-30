import 'package:flutter/material.dart';

import '../logic/format.dart';
import '../logic/labels.dart';
import '../logic/rates.dart';
import '../model/book.dart';
import 'customer_editor.dart';
import 'theme.dart';
import 'widgets.dart';

/// Customers: search, add, and open a customer to change their discount or special rates.
class CustomersTab extends StatefulWidget {
  const CustomersTab({super.key});

  @override
  State<CustomersTab> createState() => _CustomersTabState();
}

class _CustomersTabState extends State<CustomersTab> {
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
    final t = context.t;
    final pal = context.pal;
    final q = _search.text.trim().toLowerCase();
    final all = [...book.customers]..sort((a, b) => compareNames(a.name, b.name));
    final rows = all.where((c) => q.isEmpty || [c.name, c.phone, c.note].any((s) => s.toLowerCase().contains(q))).toList();
    final hasExamples = book.customers.any((c) => c.example);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 10,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(t.tabCustomers, style: display(21, FontWeight.w800, pal.text)),
            AppButton(
              label: t.addCustomer,
              icon: Icons.add_rounded,
              kind: BtnKind.primary,
              small: true,
              onPressed: () => openCustomerEditor(context),
            ),
          ],
        ),
        const SizedBox(height: 14),
        SearchBox(controller: _search, hint: t.searchCustPh, clearLabel: t.searchClear, onChanged: (_) => setState(() {})),
        const SizedBox(height: 12),
        if (hasExamples) ...[
          NoteBanner(
            text: t.examplesNote,
            action: t.removeExamples,
            onAction: () {
              store.removeExamples();
              showToast(context, t.tExamplesRemoved);
            },
          ),
          const SizedBox(height: 12),
        ],
        if (all.isEmpty)
          EmptyBox(
            text: t.noCustomersYet,
            button: AppButton(
              label: t.addCustomer,
              icon: Icons.add_rounded,
              kind: BtnKind.primary,
              small: true,
              onPressed: () => openCustomerEditor(context),
            ),
          )
        else if (rows.isEmpty)
          EmptyBox(text: t.noCustMatch(_search.text.trim()))
        else ...[
          Text(custCount(t, all.length), style: body(13, pal.muted)),
          const SizedBox(height: 12),
          ListBox(
            children: [
              for (final c in rows)
                ListRow(
                  name: c.name,
                  sub: [c.phone, c.note].where((s) => s.isNotEmpty).join(' · '),
                  tags: customerTags(book, c, context),
                  trailing: Icon(Icons.chevron_right_rounded, color: pal.muted, size: 20),
                  onTap: () => openCustomerEditor(context, id: c.id),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// The small labels under a customer: list, discount, special rates, example.
List<Widget> customerTags(Book book, Customer c, BuildContext context) {
  final t = context.t;
  final d = parseDisc(c.disc);
  final n = book.specialCount(c);
  return [
    if (book.lists.length > 1)
      Tag(book.listById(c.list).name, kind: c.list != book.lists.first.id ? TagKind.blue : TagKind.plain),
    Tag(discLabel(c.disc, t), kind: d == null || d.error ? TagKind.plain : (d.up ? TagKind.up : TagKind.gold)),
    if (n > 0) Tag(spCount(t, n), kind: TagKind.gold),
    if (c.example) Tag(t.example),
  ];
}
