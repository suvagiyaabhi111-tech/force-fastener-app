import 'dart:convert';

import 'package:flutter/material.dart';

import '../data/store.dart';
import '../logic/format.dart';
import '../platform/device.dart';
import 'price_editor.dart';
import 'theme.dart';
import 'widgets.dart';

/// Keep the same as the version in pubspec.yaml.
const appVersion = '2.0.0';

/// The CI build number, set with --dart-define=APP_BUILD=…; empty on a computer.
const appBuild = String.fromEnvironment('APP_BUILD');

/// Settings: language, prices and dates, lists and GST, business details, and backups.
class SettingsTab extends StatelessWidget {
  const SettingsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final book = store.book;
    final s = book.settings;
    final t = context.t;
    final pal = context.pal;
    final lang = store.ui.lang;
    final due = store.backupDue;
    final version = appBuild.isEmpty ? appVersion : '$appVersion ($appBuild)';
    final how = [t.how1, t.how2, t.how3, t.how6, t.how4, t.how5];
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final gstWidth = 118 * (scale < 1 ? 1.0 : (scale > 1.4 ? 1.4 : scale));

    void saved() => showToast(context, t.tSettingsSaved);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        Text(t.tabSettings, style: display(21, FontWeight.w800, pal.text)),
        const SizedBox(height: 14),
        CardBox(
          title: t.sLang,
          children: [
            Seg<String>(full: true, options: const [('en', 'English'), ('gu', 'ગુજરાતી')], value: lang, onChanged: store.setLang),
          ],
        ),
        const SizedBox(height: 14),
        CardBox(
          title: t.sPrices,
          children: [
            AppButton(label: t.editPrices, icon: Icons.edit_rounded, kind: BtnKind.primary, onPressed: () => openPriceEditor(context)),
            Field(
              label: t.sListDate,
              child: _DateButton(
                text: fmtIsoDate(s.listDate, lang, long: true),
                onTap: () async {
                  final now = DateTime.now();
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: parseIsoDate(s.listDate) ?? now,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(now.year + 5, 12, 31),
                  );
                  if (picked == null || !context.mounted) return;
                  store.setListDate(picked);
                  saved();
                },
              ),
            ),
            Field(
              label: t.sRounding,
              child: Seg<int>(
                full: true,
                options: const [(1, '₹0.01'), (50, '₹0.50'), (100, '₹1'), (500, '₹5')],
                value: s.rounding,
                onChanged: (v) {
                  store.setRounding(v);
                  saved();
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        CardBox(
          title: t.sLists,
          children: [
            for (final l in book.lists)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Expanded(
                    child: Field(
                      label: t.sListName,
                      child: CommitField(
                        value: l.name,
                        onCommit: (v) {
                          if (v.trim().isEmpty) return false;
                          store.renameList(l.id, v);
                          saved();
                          return true;
                        },
                      ),
                    ),
                  ),
                  SizedBox(
                    width: gstWidth,
                    child: Field(
                      label: t.sGst,
                      child: CommitField(
                        value: fmtDec(l.gst),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        onCommit: (v) {
                          final n = parseNum(v);
                          if (n == null || n.isNaN || n < 0 || n >= 100) {
                            showToast(context, t.tBadNumber, error: true);
                            return false;
                          }
                          store.setListGst(l.id, n);
                          saved();
                          return true;
                        },
                      ),
                    ),
                  ),
                ],
              ),
            Text(t.sGstHelp, style: body(12.5, pal.muted)),
          ],
        ),
        const SizedBox(height: 14),
        CardBox(
          title: t.sBusiness,
          children: [
            Field(
              label: t.sBizName,
              child: CommitField(
                value: s.bizName,
                onCommit: (v) {
                  store.setBusiness(bizName: v);
                  saved();
                  return true;
                },
              ),
            ),
            Field(
              label: t.sContact,
              child: CommitField(
                value: s.contact,
                hint: t.sContactPh,
                onCommit: (v) {
                  store.setBusiness(contact: v);
                  saved();
                  return true;
                },
              ),
            ),
            Field(
              label: t.sFooter,
              child: CommitField(
                value: s.footer,
                hint: t.sFooterPh,
                onCommit: (v) {
                  store.setBusiness(footer: v);
                  saved();
                  return true;
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        CardBox(
          title: t.sBackup,
          children: [
            Text(t.backupNote, style: body(13, pal.muted)),
            Text(
              '${s.lastBackup > 0 ? t.lastBackup(fmtMillis(s.lastBackup, lang, long: true)) : t.noBackup}${due ? ' ${t.backupDue}' : ''}',
              style: body(13, due ? pal.danger : pal.muted, weight: FontWeight.w600),
            ),
            BtnRow(
              children: [
                AppButton(
                  label: t.backupShare,
                  icon: Icons.share_rounded,
                  kind: BtnKind.primary,
                  onPressed: () => _backup(context, save: false),
                ),
                AppButton(label: t.backupSave, icon: Icons.download_rounded, onPressed: () => _backup(context, save: true)),
              ],
            ),
            AppButton(label: t.backupRestore, icon: Icons.settings_backup_restore_rounded, onPressed: () => _restore(context)),
            Text(t.fromOldApp, style: body(12.5, pal.muted)),
          ],
        ),
        const SizedBox(height: 14),
        CardBox(
          children: [
            Disclose(
              title: t.sHow,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 6,
                children: [
                  for (var i = 0; i < how.length; i++)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(width: 22, child: Text('${i + 1}.', style: body(14, pal.muted))),
                        Expanded(child: Text(how[i], style: body(14, pal.text))),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(t.sAbout(version), textAlign: TextAlign.center, style: body(13, pal.muted)),
      ],
    );
  }

  Future<void> _backup(BuildContext context, {required bool save}) async {
    final store = context.storeNow;
    final device = context.device;
    final t = context.t;
    final file = OutFile.text(store.backupFileName(), 'application/json', store.backupJson());
    try {
      if (save) {
        final r = await device.save(file);
        if (r == SaveResult.cancelled) return;
        store.markBackedUp();
        if (context.mounted) showToast(context, r == SaveResult.downloads ? t.tDownloaded : t.tSavedFile);
      } else {
        await device.share([file]);
        store.markBackedUp();
      }
    } catch (_) {
      if (context.mounted) showToast(context, save ? t.tSaveFail : t.tShareFail, error: true);
    }
  }

  Future<void> _restore(BuildContext context) async {
    final store = context.storeNow;
    final device = context.device;
    final t = context.t;
    final lang = store.ui.lang;
    final bytes = await device.pickFile().catchError((Object e) => null);
    if (bytes == null || !context.mounted) return;
    final backup = AppStore.readBackup(utf8.decode(bytes, allowMalformed: true));
    if (backup == null) {
      showToast(context, t.tRestoreBad, error: true);
      return;
    }
    final saved = backup.savedAt;
    final when = saved == null ? '?' : fmtDate(saved, lang, long: true);
    final ok = await confirmBox(
      context,
      text: t.restoreConfirm(when, '${backup.book.customers.length}', '${backup.book.products.length}'),
      ok: t.restoreGo,
      danger: true,
    );
    if (!ok) return;
    store.restore(backup);
    if (context.mounted) showToast(context, t.tRestored);
  }
}

class _DateButton extends StatelessWidget {
  const _DateButton({required this.text, required this.onTap});

  final String text;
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
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 46),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              spacing: 10,
              children: [
                Expanded(child: Text(text, style: body(16, pal.text, height: 1.3))),
                Icon(Icons.calendar_month_rounded, color: pal.muted, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A text box that saves when the person leaves it or presses Done.
/// [onCommit] answers false to put the old text back.
class CommitField extends StatefulWidget {
  const CommitField({super.key, required this.value, required this.onCommit, this.hint, this.keyboardType});

  final String value;
  final bool Function(String text) onCommit;
  final String? hint;
  final TextInputType? keyboardType;

  @override
  State<CommitField> createState() => _CommitFieldState();
}

class _CommitFieldState extends State<CommitField> {
  late final TextEditingController _c = TextEditingController(text: widget.value);
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _commit();
    });
  }

  @override
  void didUpdateWidget(CommitField old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus && widget.value != _c.text) _c.text = widget.value;
  }

  void _commit() {
    if (_c.text == widget.value) return;
    if (!widget.onCommit(_c.text)) _c.text = widget.value;
  }

  @override
  void dispose() {
    _focus.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppInput(controller: _c, focusNode: _focus, hint: widget.hint, keyboardType: widget.keyboardType, onSubmitted: (_) => _commit());
  }
}
