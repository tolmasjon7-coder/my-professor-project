import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// How an installed app accepts a word to look up.
enum LookupStyle {
  /// "Share" plain text to the app (Oxford and Cambridge apps).
  send,

  /// A search intent with the word as the query (Merriam-Webster).
  search,

  /// The app can only be opened; search inside it.
  openOnly,
}

/// A separate dictionary or reference app the learner may have installed.
/// English with me does not contain their content: it opens the app, and,
/// where the app supports it, passes it the word.
class DictionaryApp {
  const DictionaryApp({
    required this.name,
    required this.kind,
    required this.publisher,
    required this.package,
    required this.lookup,
    this.web,
  });

  final String name;

  /// What the app is for, e.g. "Dictionary", "Collocations".
  final String kind;
  final String publisher;
  final String package;
  final LookupStyle lookup;

  /// The publisher's own website search, if there is a free one.
  final Uri Function(String word)? web;

  static Uri _q(String base, String w) =>
      Uri.parse('$base${Uri.encodeQueryComponent(w)}');

  static final all = <DictionaryApp>[
    DictionaryApp(
      name: 'Oxford Advanced Learner\'s Dictionary',
      kind: 'Dictionary',
      publisher: 'Oxford University Press',
      package: 'com.oup.elt.oald10_gp',
      lookup: LookupStyle.send,
      web: (w) => _q(
          'https://www.oxfordlearnersdictionaries.com/search/english/?q=', w),
    ),
    DictionaryApp(
      name: 'Cambridge Advanced Learner\'s Dictionary',
      kind: 'Dictionary',
      publisher: 'Cambridge University Press',
      package: 'org.cambridge.dictionary.advanced.learners.fourth',
      lookup: LookupStyle.send,
      web: (w) => _q(
          'https://dictionary.cambridge.org/search/direct/?datasetsearch=english&q=',
          w),
    ),
    DictionaryApp(
      name: 'Merriam-Webster Dictionary',
      kind: 'Dictionary & thesaurus',
      publisher: 'Merriam-Webster',
      package: 'com.merriamwebster',
      lookup: LookupStyle.search,
      web: (w) => Uri.parse(
          'https://www.merriam-webster.com/dictionary/${Uri.encodeComponent(w)}'),
    ),
    const DictionaryApp(
      name: 'Oxford Collocations Dictionary',
      kind: 'Collocations',
      publisher: 'Oxford University Press',
      package: 'com.oup.elt.collocations',
      lookup: LookupStyle.openOnly,
    ),
    const DictionaryApp(
      name: 'Oxford Learner\'s Thesaurus',
      kind: 'Thesaurus',
      publisher: 'Oxford University Press',
      package: 'com.oup.elt.olt',
      lookup: LookupStyle.openOnly,
    ),
    DictionaryApp(
      name: 'Oxford Learner\'s Dictionary of Academic English',
      kind: 'Academic English',
      publisher: 'Oxford University Press',
      package: 'com.oup.elt.oldae',
      lookup: LookupStyle.openOnly,
      web: (w) => _q(
          'https://www.oxfordlearnersdictionaries.com/search/academic/?q=', w),
    ),
    const DictionaryApp(
      name: 'Practical English Usage',
      kind: 'Grammar & usage',
      publisher: 'Oxford University Press',
      package: 'com.oup.elt.peu4e',
      lookup: LookupStyle.send,
    ),
    const DictionaryApp(
      name: 'IELTS app',
      kind: 'IELTS practice',
      publisher: 'Installed IELTS app',
      package: 'com.rocketraven.ieltsapp',
      lookup: LookupStyle.openOnly,
    ),
  ];

  static bool get onAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static final _installed = <String, bool>{};

  /// Whether the app is installed (Android only; false elsewhere).
  Future<bool> isInstalled() async {
    if (!onAndroid) return false;
    final known = _installed[package];
    if (known != null) return known;
    var ok = false;
    try {
      ok = await _openIntent.canResolveActivity() ?? false;
    } catch (_) {
      ok = false;
    }
    return _installed[package] = ok;
  }

  AndroidIntent get _openIntent => AndroidIntent(
        action: 'android.intent.action.MAIN',
        category: 'android.intent.category.LAUNCHER',
        package: package,
        flags: const [Flag.FLAG_ACTIVITY_NEW_TASK],
      );

  /// Opens the app, passing [word] when the app supports it. Falls back to
  /// simply opening the app, then to the website.
  Future<void> open([String? word]) async {
    if (onAndroid) {
      final w = word?.trim() ?? '';
      final intents = [
        if (w.isNotEmpty && lookup == LookupStyle.send)
          AndroidIntent(
            action: 'android.intent.action.SEND',
            type: 'text/plain',
            package: package,
            arguments: {'android.intent.extra.TEXT': w},
            flags: const [Flag.FLAG_ACTIVITY_NEW_TASK],
          ),
        if (w.isNotEmpty && lookup == LookupStyle.search)
          AndroidIntent(
            action: 'android.intent.action.SEARCH',
            package: package,
            arguments: {'query': w},
            flags: const [Flag.FLAG_ACTIVITY_NEW_TASK],
          ),
        _openIntent,
      ];
      for (final intent in intents) {
        try {
          if (await intent.canResolveActivity() ?? false) {
            await intent.launch();
            return;
          }
        } catch (_) {}
      }
    }
    final site = web;
    if (site != null && word != null) {
      await launchUrl(site(word), mode: LaunchMode.externalApplication);
    }
  }
}
