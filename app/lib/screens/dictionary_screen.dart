import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_scope.dart';
import '../data/cefr_levels.dart';
import '../data/content_repository.dart';
import '../data/dictionary_apps.dart';
import '../data/open_dictionary.dart';
import '../data/word_links.dart';
import '../models/content.dart';
import '../theme.dart';
import '../widgets/dictionary_look.dart';
import '../widgets/speak_button.dart';
import '../widgets/common.dart';
import '../widgets/general_pronunciation.dart';
import '../widgets/level_badge.dart';
import '../widgets/linked_text.dart';
import '../zoom.dart';
import 'vocabulary_screen.dart';

enum DictionaryMode {
  dictionary('Dictionary', Icons.menu_book_rounded),
  collocations('Collocations', Icons.link_rounded),
  thesaurus('Thesaurus', Icons.hub_rounded);

  const DictionaryMode(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Look up any English word: the app's own IELTS entries, a general
/// dictionary and thesaurus (WordNet), collocations from the IELTS entries,
/// and the learner's installed dictionary apps and publishers' websites.
class DictionaryScreen extends StatefulWidget {
  const DictionaryScreen({
    super.key,
    this.mode = DictionaryMode.dictionary,
    this.autofocus = false,
  });

  final DictionaryMode mode;

  /// Opens the keyboard at once (the search field of the home page).
  final bool autofocus;

  @override
  State<DictionaryScreen> createState() => _DictionaryScreenState();
}

class _DictionaryScreenState extends State<DictionaryScreen> {
  final _query = TextEditingController();
  late var _mode = widget.mode;
  OpenDictionary? _open;
  Object? _openError;

  @override
  void initState() {
    super.initState();
    _query.addListener(() => setState(() {}));
    OpenDictionary.instance().then(
      (d) => mounted ? setState(() => _open = d) : null,
      onError: (Object e) => mounted ? setState(() => _openError = e) : null,
    );
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _search(String word) {
    _query.text = word;
    _query.selection = TextSelection.collapsed(offset: word.length);
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final q = _query.text.trim();
    return SectionPage(
      title: 'Dictionary',
      subtitle: 'Meanings, collocations and synonyms · your dictionary apps',
      children: [
        TextField(
          controller: _query,
          autofocus: widget.autofocus,
          textInputAction: TextInputAction.search,
          autocorrect: false,
          decoration: InputDecoration(
            hintText: 'Search a word or phrase',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: q.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: _query.clear,
                  ),
          ),
        ),
        const SizedBox(height: 10),
        SegmentedButton<DictionaryMode>(
          showSelectedIcon: false,
          style: const ButtonStyle(
            visualDensity: VisualDensity.compact,
            padding: WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 6)),
          ),
          segments: [
            for (final m in DictionaryMode.values)
              ButtonSegment(
                value: m,
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(m.label, maxLines: 1, softWrap: false),
                ),
              ),
          ],
          selected: {_mode},
          onSelectionChanged: (s) => setState(() => _mode = s.first),
        ),
        const SizedBox(height: 6),
        if (q.isEmpty)
          ..._home(context, scope.content)
        else
          ...switch (_mode) {
            DictionaryMode.dictionary => _dictionaryResults(context, q),
            DictionaryMode.collocations => _collocationResults(context, q),
            DictionaryMode.thesaurus => _thesaurusResults(context, q),
          },
      ],
    );
  }

  // ---- Start page -----------------------------------------------------------

  List<Widget> _home(BuildContext context, ContentRepository content) {
    final theme = Theme.of(context);
    final ielts = content.allWords.length;
    final collocations = _collocationIndex(content).length;
    return [
      const SectionTitle('In this app',
          subtitle: 'Work offline · tap a source to start'),
      ResponsiveGrid(
        minItemWidth: 260,
        maxColumns: 3,
        children: [
          _SourceCard(
            icon: Icons.school_rounded,
            accent: Accents.orange,
            title: 'IELTS dictionary',
            detail: '${_thousands(ielts)} words with several meanings, '
                'patterns, '
                'collocations, usage notes and UK/US audio',
            onTap: () => setState(() => _mode = DictionaryMode.dictionary),
          ),
          _SourceCard(
            icon: Icons.menu_book_rounded,
            accent: Accents.blue,
            title: 'General dictionary',
            detail: _open != null
                ? '${_thousands(_open!.length)} words and phrases with '
                    'definitions and examples'
                : _openError != null
                    ? 'Could not be loaded'
                    : 'Loading…',
            onTap: () => setState(() => _mode = DictionaryMode.dictionary),
          ),
          _SourceCard(
            icon: Icons.link_rounded,
            accent: Accents.green,
            title: 'Collocations',
            detail: '${_thousands(collocations)} collocations and patterns '
                'from the IELTS entries: type a word to see its partners',
            onTap: () => setState(() => _mode = DictionaryMode.collocations),
          ),
          _SourceCard(
            icon: Icons.hub_rounded,
            accent: Accents.lilac,
            title: 'Thesaurus',
            detail: 'Synonyms and opposites for every meaning, plus '
                '"which word when" notes',
            onTap: () => setState(() => _mode = DictionaryMode.thesaurus),
          ),
        ],
      ),
      SectionTitle(
        DictionaryApp.onAndroid ? 'Your dictionary apps' : 'Dictionary websites',
        subtitle: DictionaryApp.onAndroid
            ? 'Open each app from here; Oxford, Cambridge and '
                'Merriam-Webster also receive the word you search'
            : 'The publishers\' own websites, opened in your browser',
      ),
      ResponsiveGrid(
        minItemWidth: 280,
        maxColumns: 3,
        children: [
          for (final app in DictionaryApp.all)
            if (DictionaryApp.onAndroid || app.web != null)
              _AppCard(app: app, word: _query.text.trim()),
        ],
      ),
      const SectionTitle('Pronunciation packs'),
      const AppCard(child: PronunciationPacksCard()),
      const SectionTitle('CEFR levels'),
      const LevelLegend(),
      Padding(
        padding: const EdgeInsets.fromLTRB(6, 14, 6, 4),
        child: Text.rich(
          TextSpan(
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            children: [
              const TextSpan(
                  text: 'Levels come from the CEFR-J Wordlist (A1–B2, Tokyo '
                      'University of Foreign Studies) and the Octanove '
                      'C1/C2 list. The general dictionary and thesaurus use '
                      '${OpenDictionary.sourceName} (free licence). '
                      'The apps above are separate products of their '
                      'publishers; their content is not part of English '
                      'with me. '),
              WidgetSpan(
                alignment: PlaceholderAlignment.baseline,
                baseline: TextBaseline.alphabetic,
                child: InkWell(
                  onTap: () => _showLicence(context),
                  child: Text('Sources and licences',
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.accent,
                          fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ),
    ];
  }

  Future<void> _showLicence(BuildContext context) async {
    final bundle = DefaultAssetBundle.of(context);
    final text = '${await bundle.loadString(CefrLevels.licenceAsset)}\n\n'
        '${await bundle.loadString(OpenDictionary.licenceAsset)}';
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sources and licences'),
        content: SingleChildScrollView(child: Text(text)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  // ---- Dictionary -------------------------------------------------------------

  List<Widget> _dictionaryResults(BuildContext context, String q) {
    final content = AppScope.of(context).content;
    final lower = q.toLowerCase();
    final ielts = [
      for (final w in _ieltsWords(content))
        if (w.word.toLowerCase().startsWith(lower)) w,
    ]..sort((a, b) => a.word.length.compareTo(b.word.length));
    final shown = {for (final w in ielts) w.word.toLowerCase()};
    final general = [
      for (final h in _open?.startingWith(q, limit: 40) ?? const <String>[])
        if (!shown.contains(h.toLowerCase())) h,
    ];
    return [
      if (ielts.isEmpty && general.isEmpty && _open != null)
        _empty(context, q),
      if (ielts.isNotEmpty) ...[
        const SectionTitle('IELTS dictionary'),
        for (final w in ielts.take(20))
          _ResultTile(
            title: w.word,
            subtitle: '${w.pos} · ${w.definition}',
            badge: w.level != null
                ? EntryLevelBadge(w)
                : Tag('IELTS',
                    color: AppColors.accentInk,
                    background: AppColors.accentSoft),
            onTap: () => openWord(context, w),
          ),
      ],
      if (general.isNotEmpty) ...[
        const SectionTitle('General dictionary'),
        for (final h in general.take(30))
          _ResultTile(
            title: h,
            subtitle: _firstDefinition(h),
            badge: WordLevelBadge(h),
            onTap: () => _openGeneral(context, h),
          ),
      ],
      if (_open == null && _openError == null)
        const Padding(
          padding: EdgeInsets.all(20),
          child: Center(child: CircularProgressIndicator()),
        ),
      const SizedBox(height: 8),
      _LookUpElsewhere(word: q),
    ];
  }

  String _firstDefinition(String headword) {
    final e = _open?.lookup(headword);
    if (e == null || e.senses.isEmpty) return '';
    final s = e.senses.first;
    return '${s.pos} · ${s.definition}';
  }

  void _openGeneral(BuildContext context, String headword) {
    final entry = _open?.lookup(headword);
    if (entry == null) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => OpenEntryScreen(entry: entry),
    ));
  }

  // ---- Collocations -------------------------------------------------------

  static List<({String phrase, Word word})>? _colIndex;

  static List<({String phrase, Word word})> _collocationIndex(
      ContentRepository content) {
    return _colIndex ??= [
      for (final w in content.allWords) ...[
        for (final c in w.collocations) (phrase: c, word: w),
        for (final p in w.patterns) (phrase: p.pattern, word: w),
      ],
    ];
  }

  List<Widget> _collocationResults(BuildContext context, String q) {
    final content = AppScope.of(context).content;
    final re = RegExp('\\b${RegExp.escape(q.toLowerCase())}',
        caseSensitive: false);
    final hits = [
      for (final c in _collocationIndex(content))
        if (re.hasMatch(c.phrase) || c.word.word.toLowerCase() == q.toLowerCase())
          c,
    ];
    final byWord = <Word, List<String>>{};
    for (final h in hits) {
      (byWord[h.word] ??= []).add(h.phrase);
    }
    final words = byWord.keys.toList()
      ..sort((a, b) {
        final ea = a.word.toLowerCase() == q.toLowerCase() ? 0 : 1;
        final eb = b.word.toLowerCase() == q.toLowerCase() ? 0 : 1;
        return ea != eb ? ea - eb : a.word.compareTo(b.word);
      });
    final theme = Theme.of(context);
    return [
      if (words.isEmpty) _empty(context, q),
      if (words.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
          child: Text(
              '${hits.length} collocations with "$q" in '
              '${words.length} entries',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ),
      for (final w in words.take(40))
        AppCard(
          onTap: () => openWord(context, w),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text.rich(TextSpan(children: [
                      TextSpan(
                          text: w.word, style: theme.textTheme.titleMedium),
                      TextSpan(
                          text: '  ${w.pos}',
                          style: theme.textTheme.bodySmall?.copyWith(
                              fontStyle: FontStyle.italic,
                              color: theme.colorScheme.onSurfaceVariant)),
                      if (w.level != null)
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: EntryLevelBadge(w),
                          ),
                        ),
                    ])),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final p in byWord[w]!)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Accents.green.$2,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: EmphasisText(p,
                                words: {q},
                                style: theme.textTheme.bodySmall
                                    ?.copyWith(color: AppColors.ink)),
                          ),
                          SpeakButton(p, size: 16),
                          const SizedBox(width: 4),
                          WordLevelBadge(p,
                              phrase: true, atLeast: w.level),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      const SizedBox(height: 8),
      _LookUpElsewhere(word: q, kinds: const {'Collocations', 'Dictionary'}),
    ];
  }

  // ---- Thesaurus ------------------------------------------------------------

  List<Widget> _thesaurusResults(BuildContext context, String q) {
    final content = AppScope.of(context).content;
    final theme = Theme.of(context);
    final ours = content.lookupWord(q);
    final entry = _open?.lookup(q);
    final senses = [
      for (final s in entry?.senses ?? const <OpenSense>[])
        if (s.synonyms.isNotEmpty || s.antonyms.isNotEmpty) s,
    ];
    Widget chips(List<String> words, (Color, Color) accent) => Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final w in words)
              ActionChip(
                label: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(w),
                  const SizedBox(width: 6),
                  WordLevelBadge(w),
                ]),
                backgroundColor: accent.$2,
                side: BorderSide.none,
                labelStyle: theme.textTheme.bodySmall
                    ?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w600),
                onPressed: () => _search(w),
              ),
          ],
        );
    final suggestions = [
      if (ours == null && entry == null)
        for (final h in _open?.startingWith(q, limit: 8) ?? const <String>[])
          h,
    ];
    return [
      if (ours != null)
        AppCard(
          onTap: () => openWord(context, ours),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                  child: Text('${ours.word} · IELTS entry',
                      style: theme.textTheme.titleMedium),
                ),
                if (ours.level != null) ...[
                  EntryLevelBadge(ours),
                  const SizedBox(width: 6),
                ],
                const Icon(Icons.chevron_right_rounded),
              ]),
              if (ours.synonyms.isNotEmpty) ...[
                const SizedBox(height: 8),
                chips(ours.synonyms, Accents.lilac),
              ],
              if (ours.usage != null) ...[
                const SizedBox(height: 10),
                EmphasisText(ours.usage!,
                    style: theme.textTheme.bodySmall?.copyWith(height: 1.45)),
              ],
            ],
          ),
        ),
      for (final s in senses)
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(TextSpan(children: [
                TextSpan(
                    text: '${s.pos}  ',
                    style: theme.textTheme.labelMedium?.copyWith(
                        color: Accents.lilac.$1, fontWeight: FontWeight.w700)),
                TextSpan(text: s.definition, style: theme.textTheme.bodyMedium),
              ])),
              if (s.synonyms.isNotEmpty) ...[
                const SizedBox(height: 8),
                chips(s.synonyms, Accents.lilac),
              ],
              if (s.antonyms.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('Opposite', style: theme.textTheme.labelMedium),
                const SizedBox(height: 4),
                chips(s.antonyms, Accents.orange),
              ],
            ],
          ),
        ),
      if (ours == null && senses.isEmpty && _open != null) ...[
        _empty(context, q),
        if (suggestions.isNotEmpty) chips(suggestions, Accents.blue),
      ],
      const SizedBox(height: 8),
      _LookUpElsewhere(word: q, kinds: const {'Thesaurus', 'Dictionary & thesaurus'}),
    ];
  }

  // ---- Helpers ------------------------------------------------------------------

  static List<Word>? _ieltsCache;
  static List<Word> _ieltsWords(ContentRepository content) =>
      _ieltsCache ??= {
        for (final w in content.allWords) w.word.toLowerCase(): w,
      }.values.toList();

  Widget _empty(BuildContext context, String q) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 16, 6, 8),
      child: Text('Nothing found for "$q" here. Check the spelling, or look '
          'it up in your dictionary apps below.',
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
    );
  }

  static String _thousands(int n) => n >= 1000
      ? '${n ~/ 1000},${(n % 1000).toString().padLeft(3, '0')}'
      : '$n';
}

/// Opens the app's own entry for [word].
void openWord(BuildContext context, Word word) => Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => WordDetailScreen(word: word)));

/// Opens the entry of [headword]: the app's own if it has one, otherwise the
/// general dictionary's. Going back returns to the same place in the text.
Future<void> openEntry(BuildContext context, String headword) async {
  final ours = AppScope.of(context).content.lookupWord(headword);
  if (ours != null) return openWord(context, ours);
  final links = WordLinks.ready.value;
  final entry = links != null
      ? links.general(headword)
      : (await OpenDictionary.instance()).lookup(headword);
  if (entry == null || !context.mounted) return;
  Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => OpenEntryScreen(entry: entry)));
}

/// The dictionary apps or publishers' websites on a page of their own.
class DictionaryAppsScreen extends StatelessWidget {
  const DictionaryAppsScreen({super.key});

  @override
  Widget build(BuildContext context) => SectionPage(
        title: DictionaryApp.onAndroid ? 'Dictionary apps' : 'Dictionary websites',
        children: [
          ResponsiveGrid(
            minItemWidth: 280,
            maxColumns: 3,
            children: [
              for (final app in DictionaryApp.all)
                if (DictionaryApp.onAndroid || app.web != null)
                  _AppCard(app: app, word: ''),
            ],
          ),
        ],
      );
}

class _SourceCard extends StatelessWidget {
  const _SourceCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final IconData icon;
  final (Color, Color) accent;
  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBubble(icon: icon, color: accent.$1, background: accent.$2),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(detail,
                    style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge,
  });

  final String title;
  final String subtitle;
  final Widget? badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall),
                if (subtitle.isNotEmpty)
                  Text(subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
          if (badge != null) ...[
            const SizedBox(width: 8),
            badge!,
          ],
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
    );
  }
}

/// A card for one dictionary app (or its website on desktop).
class _AppCard extends StatelessWidget {
  const _AppCard({required this.app, required this.word});

  final DictionaryApp app;
  final String word;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconBubble(
                icon: switch (app.kind) {
                  'Collocations' => Icons.link_rounded,
                  'Thesaurus' => Icons.hub_rounded,
                  'Grammar & usage' => Icons.architecture_rounded,
                  'IELTS practice' => Icons.school_rounded,
                  _ => Icons.menu_book_rounded,
                },
                color: Accents.navy.$1,
                background: Accents.navy.$2,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(app.name, style: theme.textTheme.titleSmall),
                    Text('${app.kind} · ${app.publisher}',
                        style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (DictionaryApp.onAndroid)
            FutureBuilder<bool>(
              future: app.isInstalled(),
              builder: (context, snap) {
                final installed = snap.data ?? false;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (installed)
                      FilledButton.tonalIcon(
                        onPressed: () => app.open(word.isEmpty ? null : word),
                        icon: const Icon(Icons.open_in_new_rounded),
                        label: const Text('Open app'),
                      )
                    else if (snap.connectionState == ConnectionState.done)
                      OutlinedButton.icon(
                        onPressed: () => launchUrl(
                          Uri.parse('https://play.google.com/store/apps/'
                              'details?id=${app.package}'),
                          mode: LaunchMode.externalApplication,
                        ),
                        icon: const Icon(Icons.shop_rounded),
                        label: const Text('Not installed · Play Store'),
                      ),
                    if (app.web != null)
                      TextButton.icon(
                        onPressed: () => launchUrl(
                            app.web!(word.isEmpty ? 'english' : word),
                            mode: LaunchMode.externalApplication),
                        icon: const Icon(Icons.public_rounded),
                        label: const Text('Website'),
                      ),
                  ],
                );
              },
            )
          else if (app.web != null)
            FilledButton.tonalIcon(
              onPressed: () => launchUrl(
                  app.web!(word.isEmpty ? 'english' : word),
                  mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.public_rounded),
              label: const Text('Open website'),
            ),
        ],
      ),
    );
  }
}

/// "Look it up in" buttons: installed apps (Android) and publishers'
/// websites, for one word. [kinds] limits the apps shown.
class _LookUpElsewhere extends StatelessWidget {
  const _LookUpElsewhere({required this.word, this.kinds});

  final String word;
  final Set<String>? kinds;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
          child: Text('Look up "$word" in',
              style: theme.textTheme.labelLarge
                  ?.copyWith(fontWeight: FontWeight.w700)),
        ),
        DictionaryLookupButtons(word: word, kinds: kinds),
      ],
    );
  }
}

/// Buttons that open [word] in each installed dictionary app (Android) or on
/// the publisher's website.
class DictionaryLookupButtons extends StatelessWidget {
  const DictionaryLookupButtons({super.key, required this.word, this.kinds});

  final String word;
  final Set<String>? kinds;

  @override
  Widget build(BuildContext context) {
    final apps = [
      for (final a in DictionaryApp.all)
        if (kinds == null || kinds!.contains(a.kind)) a,
    ];
    if (!DictionaryApp.onAndroid) {
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final a in apps)
            if (a.web != null)
              OutlinedButton.icon(
                onPressed: () => launchUrl(a.web!(word),
                    mode: LaunchMode.externalApplication),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: Text(_short(a.name)),
              ),
        ],
      );
    }
    return FutureBuilder<List<bool>>(
      future: Future.wait([for (final a in apps) a.isInstalled()]),
      builder: (context, snap) {
        final installed = snap.data;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (i, a) in apps.indexed)
              if (installed != null && installed[i])
                FilledButton.tonalIcon(
                  onPressed: () => a.open(word),
                  icon: const Icon(Icons.apps_rounded, size: 18),
                  label: Text('${_short(a.name)} app'),
                )
              else if (a.web != null)
                OutlinedButton.icon(
                  onPressed: () => launchUrl(a.web!(word),
                      mode: LaunchMode.externalApplication),
                  icon: const Icon(Icons.public_rounded, size: 18),
                  label: Text(_short(a.name)),
                ),
          ],
        );
      },
    );
  }

  static String _short(String name) => switch (name) {
        'Oxford Advanced Learner\'s Dictionary' => 'Oxford',
        'Cambridge Advanced Learner\'s Dictionary' => 'Cambridge',
        'Merriam-Webster Dictionary' => 'Merriam-Webster',
        'Oxford Collocations Dictionary' => 'Oxford Collocations',
        'Oxford Learner\'s Thesaurus' => 'Oxford Thesaurus',
        'Oxford Learner\'s Dictionary of Academic English' => 'Oxford Academic',
        _ => name,
      };
}

/// A general-dictionary entry: meanings by part of speech, examples,
/// synonyms and opposites.
class OpenEntryScreen extends StatelessWidget {
  const OpenEntryScreen({super.key, required this.entry});

  final OpenEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = DictLook.theme(Theme.of(context));
    final content = AppScope.of(context).content;
    final ours = content.lookupWord(entry.headword);
    final byPos = <String, List<OpenSense>>{};
    for (final s in entry.senses) {
      (byPos[s.pos] ??= []).add(s);
    }
    return Theme(
      data: theme,
      child: Scaffold(
      appBar: AppBar(
        actions: const [ZoomButton(), SizedBox(width: 8)],
      ),
      body: PageBody(
        maxWidth: 820,
        children: [
          const SizedBox(height: 14),
          DictHeadword(entry.headword, pos: byPos.keys.join(', ')),
          const SizedBox(height: 12),
          GeneralPronunciation(
            word: entry.headword,
            partsOfSpeech: byPos.keys.toList(),
            // IELTS words play their recordings on the IELTS entry
            buttons: ours == null,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              WordLevelBadge(entry.headword),
              Tag(plural(entry.senses.length, 'meaning'),
                  color: AppColors.ink, background: AppColors.cool),
            ],
          ),
          if (ours != null) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: () => openWord(context, ours),
                icon: const Icon(Icons.school_rounded),
                label: const Text('Open the IELTS entry'),
              ),
            ),
          ],
          for (final MapEntry(key: pos, value: senses) in byPos.entries) ...[
            if (byPos.length > 1)
              DictSection(
                title: pos,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (i, s) in senses.indexed)
                      _sense(theme, s, senses.length > 1 ? i + 1 : null),
                  ],
                ),
              )
            else ...[
              const SizedBox(height: 14),
              for (final (i, s) in senses.indexed)
                _sense(theme, s, senses.length > 1 ? i + 1 : null),
            ],
          ],
          DictSection(
            title: 'Look it up in your dictionaries',
            child: DictionaryLookupButtons(word: entry.headword),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 16, 4, 4),
            child: Text('Source: ${OpenDictionary.sourceName}.',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ),
        ],
      ),
      ),
    );
  }

  /// WordNet's typewriter marks (`word', --) as ordinary punctuation.
  static String _tidy(String s) =>
      s.replaceAllMapped(RegExp("`+([^`']*)'+"), (m) => '‘${m[1]}’')
          .replaceAll('`', '‘')
          .replaceAll(RegExp(r'\s*--\s*'), ' – ');

  /// One meaning: definition, synonyms, opposites and examples.
  Widget _sense(ThemeData theme, OpenSense s, int? number) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (number != null)
              SizedBox(
                width: number > 9 ? 32 : 24,
                child: Text('$number',
                    style: theme.textTheme.bodyLarge
                        ?.copyWith(fontWeight: FontWeight.w700, height: 1.45)),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LinkedText([TextSpan(text: _tidy(s.definition))],
                      current: entry.headword,
                      selectable: true,
                      style: theme.textTheme.bodyLarge?.copyWith(height: 1.45)),
                  if (s.synonyms.isNotEmpty)
                    _related(theme, 'SYNONYM', s.synonyms),
                  if (s.antonyms.isNotEmpty)
                    _related(theme, 'OPPOSITE', s.antonyms),
                  for (final e in s.examples)
                    DictBullet(
                      child: LinkedText(
                        [
                          ...headwordSpans(
                              _tidy(e), entry.headword),
                          WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
                            child: Padding(
                              padding: const EdgeInsets.only(left: 4),
                              child: SpeakButton(e, plain: true),
                            ),
                          ),
                        ],
                        current: entry.headword,
                        style: theme.textTheme.bodyMedium?.copyWith(
                            fontStyle: FontStyle.italic, height: 1.5),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _related(ThemeData theme, String label, List<String> words) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: LinkedText(
          [
            PlainSpan(
              text: '$label${words.length > 1 ? 'S' : ''}  ',
              style: theme.textTheme.labelSmall
                  ?.copyWith(color: DictLook.muted, letterSpacing: 0.8),
            ),
            for (final (i, w) in words.indexed) ...[
              if (i > 0) const TextSpan(text: ',  '),
              PhraseSpan(
                text: w,
                style: const TextStyle(
                    color: DictLook.link, fontWeight: FontWeight.w700),
              ),
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: WordLevelBadge(w),
                ),
              ),
            ],
          ],
          current: entry.headword,
          style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
        ),
      );
}
