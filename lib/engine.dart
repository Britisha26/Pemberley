import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

// The same rules as site/engine.js; test/engine_test.dart holds the two together.

class Chapter {
  Chapter(this.name, this.pars, this.titles);
  final String name;
  final List<List<String>> pars;
  final List<int> titles; // which of [pars] are headings
}

class Book {
  Book(this.title, this.chapters);
  final String title;
  final List<Chapter> chapters;
}

class Sentence {
  Sentence(this.text, this.book, this.chapter, this.par, this.number);
  final String text;
  final int book, chapter, par;
  final int number; // counts paragraphs from 1; 0 for a heading
}

class Word {
  Word(this.word);
  final String word;
  final at = <int>[]; // sentence ids
  int count = 0;
  bool name = false; // only ever seen with a capital
  bool _lower = false, _midCap = false;
}

/// [root] is empty when the meaning belongs to the word itself.
typedef Meaning = ({String root, String kind, String text});

// Contractions of "is" keep their 's; every other 's is a possessive and is dropped.
const _keepS = {
  "it's", "that's", "he's", "she's", "there's", "here's", "what's", "who's", //
  "let's", "where's", "how's",
};
const _accented = 'àáâãäåçèéêëìíîïñòóôõöùúûüýÿ';
const _plain = 'aaaaaaceeeeiiiinooooouuuuyy';

bool _letter(int c) =>
    c >= 97 && c <= 122 ||
    c >= 65 && c <= 90 ||
    c >= 0xC0 && c <= 0xFF && c != 0xD7 && c != 0xF7;
bool _alnum(int c) => _letter(c) || c >= 48 && c <= 57;

/// Where each word of [s] starts and ends.
List<(int, int)> tokens(String s) {
  final out = <(int, int)>[];
  final n = s.length;
  var i = 0;
  while (i < n) {
    if (!_alnum(s.codeUnitAt(i))) {
      i++;
      continue;
    }
    var j = i + 1;
    while (j < n && _alnum(s.codeUnitAt(j))) {
      j++;
    }
    while (j + 1 < n &&
        (s.codeUnitAt(j) == 0x27 || s.codeUnitAt(j) == 0x2019) &&
        _letter(s.codeUnitAt(j + 1))) {
      j++;
      while (j < n && _letter(s.codeUnitAt(j))) {
        j++;
      }
    }
    out.add((i, j));
    i = j;
  }
  return out;
}

List<String> normalWords(String s) => [
  for (final (a, b) in tokens(s)) normal(s.substring(a, b)),
];

String normal(String word) {
  final t = word
      .toLowerCase()
      .replaceAll('’', "'")
      .replaceAllMapped(
        RegExp('[$_accented]'),
        (m) => _plain[_accented.indexOf(m[0]!)],
      );
  return t.endsWith("'s") && !_keepS.contains(t)
      ? t.substring(0, t.length - 2)
      : t;
}

class Engine {
  Engine._(this.books, this.notes, this.meanings) {
    _index();
  }

  /// Takes the website's own data files, so there is one copy of the text.
  factory Engine.fromSite(
    Uint8List data,
    Uint8List notesJs,
    Uint8List meaningsJs,
  ) {
    final books = [
      for (final b in _json(data) as List)
        Book(b['title'], [
          for (final c in b['chapters'])
            Chapter(c['name'], [
              for (final p in c['pars']) (p as List).cast<String>(),
            ], ((c['titles'] ?? []) as List).cast<int>()),
        ]),
    ];
    // notes.js is written by hand, with bare keys, so it isn't JSON.
    final notes = {
      for (final m in RegExp(
        r'''["']?([a-z][a-z'-]*)["']?\s*:\s*"((?:[^"\\]|\\.)*)"''',
      ).allMatches(utf8.decode(notesJs)))
        m[1]!: jsonDecode('"${m[2]}"') as String,
    };
    final meanings = {
      for (final e in (_json(meaningsJs) as Map<String, dynamic>).entries)
        e.key: [
          for (final m in e.value)
            (root: m[0] as String, kind: m[1] as String, text: m[2] as String),
        ],
    };
    return Engine._(books, notes, meanings);
  }

  static Object? _json(Uint8List js) {
    final s = utf8.decode(js);
    // A raw line break can't be inside a string, so this only drops trailing commas.
    return jsonDecode(
      s
          .substring(
            s.indexOf('=', s.indexOf('globalThis.')) + 1,
            s.lastIndexOf(';'),
          )
          .replaceAll(',\n]', ']')
          .replaceAll(',\n}', '}'),
    );
  }

  final List<Book> books;
  final Map<String, String> notes;
  final Map<String, List<Meaning>> meanings;
  final sents = <Sentence>[];
  final words = <Word>[];
  final _ids = <String, int>{};
  final _stream = <int>[]; // every word in order, as word ids
  final _offset = <int>[]; // sentence id -> where it starts in _stream

  void _index() {
    final seen = <String, int>{}; // spelling as printed -> word id
    for (final (b, book) in books.indexed) {
      for (final (c, chapter) in book.chapters.indexed) {
        var next = 1;
        for (final (p, par) in chapter.pars.indexed) {
          final number = chapter.titles.contains(p) ? 0 : next++;
          for (final text in par) {
            final s = sents.length;
            sents.add(Sentence(text, b, c, p, number));
            _offset.add(_stream.length);
            for (final (i, (from, to)) in tokens(text).indexed) {
              final raw = text.substring(from, to);
              final id = seen[raw] ??= _ids.putIfAbsent(normal(raw), () {
                words.add(Word(normal(raw)));
                return words.length - 1;
              });
              final w = words[id];
              w.count++;
              if (raw[0] == raw[0].toLowerCase()) {
                w._lower = true;
              } else if (i > 0) {
                w._midCap = true;
              }
              if (w.at.isEmpty || w.at.last != s) w.at.add(s);
              _stream.add(id);
            }
          }
        }
      }
    }
    _offset.add(_stream.length);
    for (final w in words) {
      w.name = !w._lower && w._midCap && w.word != 'i';
    }
  }

  bool has(String w) => _ids.containsKey(w);
  Word get(String w) => words[_ids[w]!];

  /// A different word with an Austen-era note each day.
  String wordOfTheDay(DateTime now) {
    final noted = notes.keys.where(has).toList();
    final day = DateTime.utc(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime.utc(2027)).inDays;
    return noted[day * 101 % noted.length]; // 101 so that days don't run A to Z
  }

  /// The short line shown beside a word in lists.
  String brief(String w) => notes[w] ?? meanings[w]?.first.text ?? '';

  int _mostUsed(Word a, Word b) =>
      a.count != b.count ? b.count - a.count : _ids[a.word]! - _ids[b.word]!;

  /// Other forms of a word that really occur in the books.
  List<String> forms(String word) {
    final found = <String>{};
    for (final set in _irregular) {
      if (set.contains(word)) found.addAll(set);
    }
    if (found.isEmpty) {
      final bases = [word];
      if (!_falseBase.contains(word)) {
        for (final suffix in ['s', 'es', 'd', 'ed', 'ing', 'ies', 'ied']) {
          if (!word.endsWith(suffix)) continue;
          final stem = word.substring(0, word.length - suffix.length);
          final cut = stem.isEmpty ? '' : stem.substring(0, stem.length - 1);
          for (final b in [stem, '${stem}e', '${stem}y', cut]) {
            if (b.length > 2 && has(b) && _inflect(b).contains(word)) {
              bases.add(b);
            }
          }
        }
      }
      for (final b in bases) {
        found.add(b);
        found.addAll(_inflect(b).where((f) => !_falseBase.contains(f)));
      }
    }
    found.remove(word);
    return [
      for (final w in found.where(has).map(get).toList()..sort(_mostUsed))
        w.word,
    ];
  }

  /// Sentences containing any of these words.
  List<int> linesWith(Iterable<String> list) =>
      {for (final w in list.where(has)) ...get(w).at}.toList()..sort();

  /// Sentences containing these words side by side, and how often that happens.
  ({List<int> lines, int count}) phrase(List<String> list) {
    if (list.isEmpty || !list.every(has)) return (lines: [], count: 0);
    final want = [for (final w in list) _ids[w]!];
    final rarest = list.map(get).reduce((a, b) => b.count < a.count ? b : a);
    final lines = <int>[];
    var count = 0;
    for (final s in rarest.at) {
      var hits = 0;
      next:
      for (var i = _offset[s]; i + want.length <= _offset[s + 1]; i++) {
        for (var k = 0; k < want.length; k++) {
          if (_stream[i + k] != want[k]) continue next;
        }
        hits++;
      }
      if (hits > 0) lines.add(s);
      count += hits;
    }
    return (lines: lines, count: count);
  }

  /// "agree*" -> every word that starts that way.
  List<String> matching(String pattern) {
    final parts = pattern
        .split('*')
        .map((p) => normal(p).replaceAll(RegExp("[^a-z0-9']"), ''));
    final re = RegExp('^${parts.join('.*')}\$');
    return [
      for (final w
          in words.where((w) => re.hasMatch(w.word)).toList()..sort(_mostUsed))
        w.word,
    ];
  }

  /// Closest spellings, for a word that isn't in the books.
  List<String> near(String word) {
    final limit = max(1, min(3, word.length / 3));
    final close = <(int, Word)>[];
    for (final w in words) {
      if ((w.word.length - word.length).abs() >= 3) continue;
      final d = _distance(word, w.word);
      if (d <= limit) close.add((d, w));
    }
    close.sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : _mostUsed(a.$2, b.$2));
    return [for (final (_, w) in close.take(8)) w.word];
  }
}

int _distance(String a, String b) {
  var row = List.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final next = [i];
    for (var j = 1; j <= b.length; j++) {
      next.add(
        min(
          min(next[j - 1], row[j]) + 1,
          row[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1),
        ),
      );
    }
    row = next;
  }
  return row.last;
}

List<String> _inflect(String b) => [
  '${b}s',
  '${b}ed',
  '${b}ing',
  if (RegExp(r'(s|x|z|ch|sh|o)$').hasMatch(b)) '${b}es',
  if (RegExp(r'[^aeiou]y$').hasMatch(b)) ...[
    '${b.substring(0, b.length - 1)}ies',
    '${b.substring(0, b.length - 1)}ied',
  ],
  if (b.endsWith('e')) ...['${b}d', '${b.substring(0, b.length - 1)}ing'],
  if (RegExp(r'[^aeiou][aeiou][bdglmnprt]$').hasMatch(b)) ...[
    '$b${b[b.length - 1]}ed',
    '$b${b[b.length - 1]}ing',
  ],
];

final _irregular = [
  for (final set in _irregularText.split('|')) set.split(' '),
];
const _irregularText =
    'be am is are was were been being|have has had having|do does did done '
    'doing|go goes went gone going|say says said saying|see sees saw seen '
    'seeing|come comes came coming|take takes took taken taking|give gives '
    'gave given giving|know knows knew known knowing|think thinks thought '
    'thinking|find finds found finding|feel feels felt feeling|leave '
    'leaves left leaving|make makes made making|tell tells told telling|'
    'speak speaks spoke spoken speaking|write writes wrote written writing|'
    'read reads reading|hear hears heard hearing|sit sits sat sitting|'
    'stand stands stood standing|begin begins began begun beginning|bring '
    'brings brought bringing|keep keeps kept keeping|hold holds held '
    'holding|meet meets met meeting|run runs ran running|draw draws drew '
    'drawn drawing|drive drives drove driven driving|break breaks broke '
    'broken breaking|bear bears bore borne bearing|fall falls fell fallen '
    'falling|grow grows grew grown growing|lose loses lost losing|send '
    'sends sent sending|spend spends spent spending|teach teaches taught '
    'teaching|seek seeks sought seeking|choose chuse chooses chuses chose '
    'chosen choosing chusing|show shew shows shews showed shewed shown '
    'shewn showing shewing|eat eats ate eaten eating|drink drinks drank '
    'drunk drinking|forget forgets forgot forgotten forgetting|forgive '
    'forgives forgave forgiven forgiving|rise rises rose risen rising|sing '
    'sings sang sung singing|wear wears wore worn wearing|man men|woman '
    'women|child children|foot feet|wife wives|life lives|good better best|'
    'bad worse worst|mouse mice|tooth teeth';

// Pairs the spelling rules would join by mistake.
final _falseBase = _falseBaseText.split(' ').toSet();
const _falseBaseText =
    'evening morning during nothing something anything everything wedding '
    'being thing bring spring string king ring sing wing hundred indeed '
    'speed proceed exceed succeed news always besides perhaps princess '
    'business need seed feed deed';
