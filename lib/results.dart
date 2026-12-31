import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'books.dart';
import 'engine.dart';
import 'main.dart';
import 'study.dart';
import 'style.dart';

/// Opens a word, phrase or pattern on a page of its own.
Future<void> look(BuildContext context, String typed) async {
  final query = typed
      .toLowerCase()
      .replaceAll(RegExp(r"[^\p{L}\p{N}'’*]+", unicode: true), ' ')
      .trim();
  if (query.isEmpty) return;
  await ready;
  if (!context.mounted) return;
  unawaited(
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(
            toolbarHeight: 76,
            titleSpacing: 0,
            title: Padding(
              padding: const EdgeInsets.only(right: 16),
              child: SearchBox(text: query),
            ),
          ),
          body: SafeArea(top: false, child: Results(query)),
        ),
      ),
    ),
  );
}

class SearchBox extends StatefulWidget {
  const SearchBox({super.key, this.text = ''});
  final String text;

  @override
  State<SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends State<SearchBox> {
  late final typed = TextEditingController(text: widget.text);

  @override
  void dispose() {
    typed.dispose();
    super.dispose();
  }

  void find() {
    FocusScope.of(context).unfocus();
    look(context, typed.text);
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: typed,
    onSubmitted: (_) => find(),
    textInputAction: TextInputAction.search,
    autocorrect: false,
    style: body,
    decoration: box(
      'A word, a phrase, or agree*',
      end: IconButton(
        onPressed: find,
        icon: const Icon(Icons.search, color: gold),
        tooltip: 'Find',
      ),
    ),
  );
}

/// [text] with the searched words marked.
List<TextSpan> marked(String text, Set<String> on, [List<String>? phrase]) {
  final found = tokens(text);
  final words = [for (final (a, b) in found) normal(text.substring(a, b))];
  final hits = <int>{};
  if (phrase == null) {
    for (final (i, w) in words.indexed) {
      if (on.contains(w)) hits.add(i);
    }
  } else {
    for (var i = 0; i + phrase.length <= words.length; i++) {
      if (phrase.indexed.every((p) => words[i + p.$1] == p.$2)) {
        hits.addAll([for (var k = 0; k < phrase.length; k++) i + k]);
      }
    }
  }
  final out = <TextSpan>[];
  var at = 0;
  for (final i in hits.toList()..sort()) {
    final (a, b) = found[i];
    out.add(TextSpan(text: text.substring(at, a)));
    out.add(
      TextSpan(
        text: text.substring(a, b),
        style: const TextStyle(backgroundColor: rust, color: Color(0xFFFBEEDD)),
      ),
    );
    at = b;
  }
  return out..add(TextSpan(text: text.substring(at)));
}

String where(Sentence s) {
  final b = engine.books[s.book];
  return '${b.title}, ${b.chapters[s.chapter].name}, ${s.number == 0 ? 'title' : 'paragraph ${s.number}'}';
}

const _kinds = {'n': 'noun', 'v': 'verb', 'adj': 'adjective', 'adv': 'adverb'};

class Meanings extends StatelessWidget {
  const Meanings(this.word, {super.key});
  final String word;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final m in engine.meanings[word] ?? <Meaning>[])
        InkWell(
          onTap: m.root.isEmpty ? null : () => look(context, m.root),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: _kinds[m.kind],
                    style: const TextStyle(
                      fontStyle: FontStyle.italic,
                      color: gold,
                    ),
                  ),
                  if (m.root.isNotEmpty) ...[
                    const TextSpan(text: ' (from '),
                    TextSpan(
                      text: m.root,
                      style: const TextStyle(
                        color: gold,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                    const TextSpan(text: ')'),
                  ],
                  TextSpan(text: ' ${m.text}'),
                ],
              ),
              style: body,
            ),
          ),
        ),
    ],
  );
}

/// Every sentence that uses [query], under its meanings.
class Results extends StatefulWidget {
  const Results(this.query, {super.key, this.header});
  final String query;
  final Widget? header;

  @override
  State<Results> createState() => _ResultsState();
}

class _ResultsState extends State<Results> {
  String word = ''; // set when one plain word was searched
  List<String>? phrase;
  List<String> options = [], near = [];
  final on = <String>{};
  int book = -1, used = 0;
  List<int> lines = [], perBook = [];

  @override
  void initState() {
    super.initState();
    final q = widget.query, list = normalWords(q);
    if (q.contains('*') && !q.contains(' ')) {
      on.addAll(options = engine.matching(q));
    } else if (list.length > 1) {
      phrase = list;
    } else if (list.isNotEmpty) {
      word = list.first;
      if (engine.has(word)) {
        on.add(word);
        options = [word, ...engine.forms(word)];
      } else {
        near = engine.near(word);
      }
    }
    find();
  }

  void find() {
    if (phrase case final p?) {
      final found = engine.phrase(p);
      lines = found.lines;
      used = found.count;
    } else {
      lines = engine.linesWith(on);
      used = on.fold(0, (t, w) => t + engine.get(w).count);
    }
    perBook = List.filled(engine.books.length, 0);
    for (final s in lines) {
      perBook[engine.sents[s].book]++;
    }
    if (book >= 0 && perBook[book] == 0) book = -1;
  }

  @override
  Widget build(BuildContext context) {
    final shown = book < 0
        ? lines
        : [
            for (final s in lines)
              if (engine.sents[s].book == book) s,
          ];
    final note = engine.notes[word];
    return Lookup(
      child: CustomScrollView(
        slivers: [
          if (widget.header != null) SliverToBoxAdapter(child: widget.header),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.header != null)
                    Text(
                      'Word of the day',
                      style: soft.copyWith(fontStyle: FontStyle.italic),
                    ),
                  Wrap(
                    spacing: 20,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(widget.query, style: title),
                      ),
                      if (engine.has(word)) SaveButton(word),
                    ],
                  ),
                  if (note != null) ...[
                    const SizedBox(height: 10),
                    Text('In Austen: $note.', style: body),
                  ],
                  if (engine.has(word)) ...[
                    const SizedBox(height: 6),
                    Meanings(word),
                    TextButton(
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      onPressed: () => launchUrl(
                        Uri.https('en.wiktionary.org', '/wiki/$word'),
                        mode: LaunchMode.externalApplication,
                      ),
                      child: const Text('Look it up in Wiktionary'),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    lines.isNotEmpty
                        ? 'Used ${count(used, 'time')} in ${count(lines.length, 'sentence')}.'
                        : options.isNotEmpty
                        ? 'Choose at least one form.'
                        : 'Austen never uses this in these books.${near.isEmpty ? '' : ' Did you mean:'}',
                    style: soft,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final w in near)
                        ActionChip(
                          label: Text(w),
                          onPressed: () => look(context, w),
                        ),
                      if (options.length > 1)
                        for (final w in options.take(40))
                          FilterChip(
                            label: Text('$w ${engine.get(w).count}'),
                            selected: on.contains(w),
                            onSelected: (yes) => setState(() {
                              yes ? on.add(w) : on.remove(w);
                              find();
                            }),
                          ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (lines.isNotEmpty)
            SliverToBoxAdapter(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                child: Row(
                  spacing: 8,
                  children: [
                    for (var b = -1; b < perBook.length; b++)
                      if (b < 0 || perBook[b] > 0)
                        ChoiceChip(
                          label: Text(
                            b < 0
                                ? 'All books  ${lines.length}'
                                : '${engine.books[b].title}  ${perBook[b]}',
                          ),
                          selected: book == b,
                          onSelected: (_) => setState(() => book = b),
                        ),
                  ],
                ),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverList.separated(
              itemCount: shown.length,
              separatorBuilder: (_, _) => const Divider(),
              itemBuilder: (_, i) => sentence(shown[i]),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.header != null)
                    TextButton(
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      onPressed: () => showLicensePage(
                        context: context,
                        applicationName: 'Pemberley',
                        applicationLegalese: 'Meanings from WordNet 3.0, © 2006 Princeton University. The Austen-era notes were written by Claude.',
                      ),
                      child: const Text('Credits and licences'),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget sentence(int id) {
    final s = engine.sents[id];
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(children: marked(s.text, on, phrase)),
            style: body.copyWith(fontSize: 20),
          ),
          Row(
            children: [
              Expanded(
                child: Semantics(
                  button: true,
                  hint: 'Opens the chapter here',
                  child: InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => Reader(
                          s.book,
                          s.chapter,
                          par: s.par,
                          sentence: s.text,
                        ),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        where(s),
                        style: soft.copyWith(fontSize: 16, color: gold),
                      ),
                    ),
                  ),
                ),
              ),
              Builder(
                builder: (context) => IconButton(
                  tooltip: 'Share',
                  icon: const Icon(Icons.share_outlined, color: softInk),
                  onPressed: () {
                    final book = engine.books[s.book];
                    // An iPad shows the share sheet beside the button.
                    final box = context.findRenderObject()! as RenderBox;
                    SharePlus.instance.share(
                      ShareParams(
                        text:
                            '${s.text}\n\nJane Austen, ${book.title}, ${book.chapters[s.chapter].name}',
                        sharePositionOrigin:
                            box.localToGlobal(Offset.zero) & box.size,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Text that can be selected, with "Look up" beside Copy.
class Lookup extends StatefulWidget {
  const Lookup({super.key, required this.child});
  final Widget child;

  @override
  State<Lookup> createState() => _LookupState();
}

class _LookupState extends State<Lookup> {
  String selected = '';

  @override
  Widget build(BuildContext context) => SelectionArea(
    onSelectionChanged: (s) => selected = s?.plainText ?? '',
    contextMenuBuilder: (_, area) => Theme(
      // The menu takes the page's colour, which would hide its edges.
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(surface: olive),
      ),
      child: AdaptiveTextSelectionToolbar.buttonItems(
        anchors: area.contextMenuAnchors,
        buttonItems: [
          ContextMenuButtonItem(
            label: 'Look up',
            onPressed: () {
              area.hideToolbar();
              look(context, selected);
            },
          ),
          ...area.contextMenuButtonItems,
        ],
      ),
    ),
    child: widget.child,
  );
}
