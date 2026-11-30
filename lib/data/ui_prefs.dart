// What the app remembers about how it was left: language, open tab, picked customer,
// and the price list options. Kept in its own file next to the data.

/// Options of the Price list tab.
class ShareOptions {
  ShareOptions({
    this.cust,
    this.list = 'regular',
    this.mode = 'all',
    this.fmt = 'pdf',
    this.lang = 'en',
    this.showName = true,
    Set<String>? offCats,
    Map<String, Set<String>>? offVars,
    Set<String>? offSizes,
  }) : offCats = offCats ?? {},
       offVars = offVars ?? {},
       offSizes = offSizes ?? {};

  /// Customer the list is for; null for list prices.
  String? cust;
  String list;

  /// 'all' for everything, 'pick' for the chosen categories, types and sizes.
  String mode;

  /// 'pdf', 'image' or 'text'.
  String fmt;

  /// Language of the price list: 'en' or 'gu'.
  String lang;
  bool showName;

  /// Left out when choosing: categories, types per category, and sizes.
  Set<String> offCats;
  Map<String, Set<String>> offVars;
  Set<String> offSizes;

  bool get picking => mode == 'pick';

  factory ShareOptions.fromJson(dynamic j, {required String lang}) {
    if (j is! Map) return ShareOptions(lang: lang);
    final off = j['off'] is Map ? j['off'] as Map : const {};
    Set<String> keys(dynamic m) => m is Map
        ? {
            for (final e in m.entries)
              if (e.value == true) '${e.key}',
          }
        : <String>{};
    final vars = <String, Set<String>>{};
    final rawVars = off['vars'];
    if (rawVars is Map) {
      for (final e in rawVars.entries) {
        final set = keys(e.value);
        if (set.isNotEmpty) vars['${e.key}'] = set;
      }
    }
    final fmt = '${j['fmt']}';
    return ShareOptions(
      cust: j['cust'] is String ? j['cust'] as String : null,
      list: j['list'] is String ? j['list'] as String : 'regular',
      mode: j['mode'] == 'pick' ? 'pick' : 'all',
      fmt: const ['pdf', 'image', 'text'].contains(fmt) ? fmt : 'pdf',
      lang: j['lang'] == 'gu' ? 'gu' : (j['lang'] == 'en' ? 'en' : lang),
      showName: j['showName'] != false,
      offCats: keys(off['cats']),
      offVars: vars,
      offSizes: keys(off['sizes']),
    );
  }

  Map<String, dynamic> toJson() => {
    'cust': cust,
    'list': list,
    'mode': mode,
    'fmt': fmt,
    'lang': lang,
    'showName': showName,
    'off': {
      'cats': {for (final c in offCats) c: true},
      'vars': {
        for (final e in offVars.entries) e.key: {for (final v in e.value) v: true},
      },
      'sizes': {for (final s in offSizes) s: true},
    },
  };
}

class UiPrefs {
  UiPrefs({this.lang = 'en', this.tab = 'rates', this.cust, this.list = 'regular', this.cat = 'all', this.updNotice, ShareOptions? share})
    : share = share ?? ShareOptions(lang: lang);

  static const tabs = ['rates', 'customers', 'share', 'settings'];

  /// 'en' or 'gu'.
  String lang;
  String tab;

  /// Customer picked on the Rates tab; null shows list prices.
  String? cust;

  /// List shown on the Rates tab.
  String list;

  /// Category chip on the Rates tab, or 'all'.
  String cat;

  /// Id of a price update the app should still tell about.
  String? updNotice;
  ShareOptions share;

  factory UiPrefs.fromJson(dynamic j) {
    if (j is! Map) return UiPrefs();
    final lang = j['lang'] == 'gu' ? 'gu' : 'en';
    final tab = '${j['tab']}';
    return UiPrefs(
      lang: lang,
      tab: tabs.contains(tab) ? tab : 'rates',
      cust: j['cust'] is String ? j['cust'] as String : null,
      list: j['list'] is String ? j['list'] as String : 'regular',
      cat: j['cat'] is String ? j['cat'] as String : 'all',
      updNotice: j['updNotice'] is String ? j['updNotice'] as String : null,
      share: ShareOptions.fromJson(j['share'], lang: lang),
    );
  }

  Map<String, dynamic> toJson() => {
    'lang': lang,
    'tab': tab,
    'cust': cust,
    'list': list,
    'cat': cat,
    'updNotice': updNotice,
    'share': share.toJson(),
  };
}
