import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'glossary.dart';
import 'main.dart';
import 'results.dart';
import 'style.dart';

final study = StudyList();

/// How well a saved word is known, and when to ask about it again.
typedef Progress = ({int step, DateTime due});

/// The saved words, newest first. Kept on the phone.
class StudyList extends ChangeNotifier {
  static const _key = 'study';
  // Days until a known word comes back, longer each time it is remembered.
  static const _days = [1, 3, 7, 21, 60];
  final _store = SharedPreferencesAsync();
  var words = <String, Progress>{};

  Future<void> load() async {
    final saved = await _store.getString(_key);
    if (saved == null) return;
    words = {
      for (final [w as String, step as int, due as int]
          in jsonDecode(saved) as List)
        w: (step: step, due: DateTime.fromMillisecondsSinceEpoch(due)),
    };
  }

  List<String> due(DateTime now) => [
    for (final e in words.entries)
      if (!e.value.due.isAfter(now)) e.key,
  ];

  /// Adds a word, or starts it again from the beginning.
  void learn(String word) => _put(word, (step: 0, due: DateTime.now()));

  void remembered(String word) {
    final step = words[word]!.step;
    _put(word, (
      step: step + 1,
      due: DateTime.now().add(
        Duration(days: _days[step.clamp(0, _days.length - 1)]),
      ),
    ));
  }

  void drop(String word) {
    words = {...words}..remove(word);
    _keep();
  }

  void _put(String word, Progress p) {
    words = words.containsKey(word) ? {...words, word: p} : {word: p, ...words};
    _keep();
  }

  void _keep() {
    // A list, because JSON objects don't promise to keep their order.
    _store.setString(
      _key,
      jsonEncode([
        for (final e in words.entries)
          [e.key, e.value.step, e.value.due.millisecondsSinceEpoch],
      ]),
    );
    notifyListeners();
  }
}

class SaveButton extends StatelessWidget {
  const SaveButton(this.word, {super.key});
  final String word;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: study,
    builder: (_, _) {
      final saved = study.words.containsKey(word);
      return OutlinedButton.icon(
        style: saved ? OutlinedButton.styleFrom(backgroundColor: deep) : null,
        onPressed: () => saved ? study.drop(word) : study.learn(word),
        icon: Icon(saved ? Icons.bookmark : Icons.bookmark_outline),
        label: Text(saved ? 'Saved' : 'Save word'),
      );
    },
  );
}

class StudyPage extends StatefulWidget {
  const StudyPage({super.key});

  @override
  State<StudyPage> createState() => _StudyPageState();
}

class _StudyPageState extends State<StudyPage> {
  String card = '';
  int turn = 0; // moves to another example sentence each time round
  bool shown = false;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: study,
    builder: (context, _) {
      final all = study.words;
      final todo = study.due(DateTime.now());
      if (!todo.contains(card)) {
        card = todo.isEmpty ? '' : todo[turn % todo.length];
        shown = false;
      }
      return SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 20),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: const Text('Study list', style: title),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    all.isEmpty
                        ? 'Nothing saved yet. Open any word and choose Save word; it will appear here with its meaning and a card to test yourself.'
                        : '${count(all.length, 'word')} saved, ${todo.length} to review now. Words you know come back after a day, then at longer gaps.',
                    style: soft,
                  ),
                  if (card.isNotEmpty) flashcard(todo),
                  const SizedBox(height: 20),
                ],
              ),
            ),
            for (final e in all.entries) ...[
              const Divider(),
              WordTile(
                e.key,
                trailing: PopupMenuButton(
                  tooltip: 'Options for ${e.key}',
                  color: field,
                  icon: Icon(
                    todo.contains(e.key) ? Icons.more_vert : Icons.check_circle,
                    color: todo.contains(e.key) ? softInk : gold,
                  ),
                  itemBuilder: (_) => [
                    todo.contains(e.key)
                        ? PopupMenuItem(
                            onTap: () => study.remembered(e.key),
                            child: const Text('I know this', style: soft),
                          )
                        : PopupMenuItem(
                            onTap: () => study.learn(e.key),
                            child: const Text('Learn again', style: soft),
                          ),
                    PopupMenuItem(
                      onTap: () => study.drop(e.key),
                      child: const Text('Remove', style: soft),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    },
  );

  Widget flashcard(List<String> todo) {
    final at = engine.get(card).at;
    final s = engine.sents[at[turn % at.length]];
    final note = engine.notes[card];
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 20),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [deep, Color(0xFF1D1512)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(card, style: title.copyWith(fontSize: 36)),
          const SizedBox(height: 12),
          Text.rich(TextSpan(children: marked(s.text, {card})), style: body),
          const SizedBox(height: 4),
          Text(where(s), style: soft),
          if (shown) ...[
            const SizedBox(height: 14),
            if (note != null) Text('In Austen: $note.', style: body),
            Meanings(card),
            if (engine.brief(card).isEmpty)
              const Text(
                'No meaning on file. Open the word to look it up in Wiktionary.',
                style: body,
              ),
          ],
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (!shown)
                OutlinedButton(
                  onPressed: () => setState(() => shown = true),
                  child: const Text('Show meaning'),
                ),
              OutlinedButton(
                onPressed: () => setState(() {
                  final now = card;
                  turn++;
                  card = todo[(todo.indexOf(card) + 1) % todo.length];
                  shown = false;
                  study.learn(now); // back to the shortest gap
                }),
                child: const Text('Still learning'),
              ),
              OutlinedButton(
                onPressed: () {
                  turn++;
                  study.remembered(card);
                },
                child: const Text('I know this'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
