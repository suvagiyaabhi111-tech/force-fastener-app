import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/ui_prefs.dart';
import 'customers_tab.dart';
import 'rates_tab.dart';
import 'settings_tab.dart';
import 'share_tab.dart';
import 'theme.dart';
import 'widgets.dart';

/// The main screen: navy brand bar, the four tabs, and the tab bar at the bottom.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final pal = context.pal;
    final t = context.t;
    final tab = store.ui.tab;
    final found = UiPrefs.tabs.indexOf(tab);
    final index = found < 0 ? 0 : found;
    return PopScope(
      canPop: tab == 'rates',
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) store.setTab('rates');
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: barOverlayStyle,
        child: Scaffold(
          backgroundColor: pal.bg,
          body: Column(
            children: [
              const BrandBar(),
              if (!store.saveOk)
                Material(
                  color: pal.warnBg,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      children: [
                        Expanded(child: Text(t.errSave, style: body(13, pal.text))),
                      ],
                    ),
                  ),
                ),
              Expanded(
                child: IndexedStack(
                  index: index,
                  children: const [RatesTab(), CustomersTab(), ShareTab(), SettingsTab()],
                ),
              ),
            ],
          ),
          bottomNavigationBar: _TabBar(current: tab, backupDue: store.backupDue, onTap: store.setTab),
        ),
      ),
    );
  }
}

/// The navy bar at the top: the mark on a white plate, FORCE FASTENER, and EN / ગુ.
class BrandBar extends StatelessWidget {
  const BrandBar({super.key});

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final store = context.store;
    return Material(
      color: pal.bar,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 56,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              spacing: 11,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: Palette.white, borderRadius: BorderRadius.circular(10)),
                  alignment: Alignment.center,
                  child: Image.asset('assets/images/mark.png', height: 29, filterQuality: FilterQuality.medium),
                ),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(text: 'FORCE ', style: display(15, FontWeight.w800, Palette.white, spacing: 1.05, height: 1)),
                              TextSpan(text: 'FASTENER', style: display(15, FontWeight.w600, Palette.white, spacing: 1.05, height: 1)),
                            ],
                          ),
                          maxLines: 1,
                          textScaler: TextScaler.noScaling,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'RATE BOOK',
                        maxLines: 1,
                        textScaler: TextScaler.noScaling,
                        style: display(9.5, FontWeight.w700, Palette.gold, spacing: 2.5, height: 1),
                      ),
                    ],
                  ),
                ),
                _LangToggle(lang: store.ui.lang, onChanged: store.setLang),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LangToggle extends StatelessWidget {
  const _LangToggle({required this.lang, required this.onChanged});

  final String lang;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    Widget button(String code, String label) {
      final on = lang == code;
      return Semantics(
        selected: on,
        button: true,
        label: code == 'en' ? 'English' : 'ગુજરાતી',
        child: Material(
          color: on ? Palette.white : const Color(0x00000000),
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onChanged(code),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 32, minWidth: 40),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                child: Center(
                  widthFactor: 1,
                  child: ExcludeSemantics(
                    child: Text(
                      label,
                      textScaler: TextScaler.noScaling,
                      style: display(12, FontWeight.w700, on ? Palette.navy : pal.barMuted, height: 1),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: const Color(0x1AFFFFFF), borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, spacing: 2, children: [button('en', 'EN'), button('gu', 'ગુ')]),
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({required this.current, required this.backupDue, required this.onTap});

  final String current;
  final bool backupDue;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final t = context.t;
    final tabs = [
      ('rates', Icons.currency_rupee_rounded, t.tabRates),
      ('customers', Icons.people_alt_outlined, t.tabCustomers),
      ('share', Icons.description_outlined, t.tabShare),
      ('settings', Icons.tune_rounded, t.tabSettings),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: pal.surface,
        border: Border(top: BorderSide(color: pal.line)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: [
              for (final (id, icon, label) in tabs)
                Expanded(
                  child: _TabButton(
                    icon: icon,
                    label: label,
                    active: id == current,
                    dot: id == 'settings' && backupDue,
                    onTap: () => onTap(id),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({required this.icon, required this.label, required this.active, required this.dot, required this.onTap});

  final IconData icon;
  final String label;
  final bool active;
  final bool dot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final color = active ? pal.text : pal.muted;
    return Semantics(
      selected: active,
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            Positioned.fill(
              child: ExcludeSemantics(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 4,
                  children: [
                    Icon(icon, size: 23, color: color),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(label, maxLines: 1, style: body(11.5, color, weight: FontWeight.w600, height: 1.1)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (active)
              Align(
                alignment: Alignment.topCenter,
                child: FractionallySizedBox(
                  widthFactor: 0.44,
                  child: Container(
                    height: 3,
                    decoration: const BoxDecoration(
                      color: Palette.gold,
                      borderRadius: BorderRadius.vertical(bottom: Radius.circular(3)),
                    ),
                  ),
                ),
              ),
            if (dot)
              Positioned(
                top: 10,
                left: 0,
                right: 0,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 26),
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(color: pal.warn, shape: BoxShape.circle),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
