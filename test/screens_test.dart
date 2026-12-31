import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pemberley/books.dart';
import 'package:pemberley/engine.dart';
import 'package:pemberley/glossary.dart';
import 'package:pemberley/main.dart';
import 'package:pemberley/results.dart';
import 'package:pemberley/study.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUpAll(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    engine = Engine.fromSite(
      File('site/data.js').readAsBytesSync(),
      File('site/notes.js').readAsBytesSync(),
      File('site/meanings.js').readAsBytesSync(),
    );
  });

  Future<void> show(WidgetTester t, Widget w) async {
    await t.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: Scaffold(body: w),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('a word, a phrase, a misspelling', (t) async {
    await show(t, const Results('sensible'));
    expect(find.text('Used 154 times in 152 sentences.'), findsOneWidget);
    await show(t, const Results('universally acknowledged'));
    expect(find.textContaining('Used 1 time in 1 sentence.'), findsOneWidget);
    await show(t, const Results('sensable'));
    expect(find.widgetWithText(ActionChip, 'sensible'), findsOneWidget);
  });

  testWidgets('switching every form off asks for one', (t) async {
    await show(t, const Results('agreeing'));
    await t.tap(
      find.widgetWithText(
        FilterChip,
        'agreeing ${engine.get('agreeing').count}',
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Choose at least one form.'), findsOneWidget);
  });

  testWidgets('the glossary filters and sorts', (t) async {
    await show(t, const Glossary());
    await t.enterText(find.byType(TextField), 'sensibility');
    await t.pumpAndSettle();
    expect(find.widgetWithText(WordTile, 'sensibility'), findsOneWidget);
    expect(find.widgetWithText(WordTile, 'insensibility'), findsOneWidget);
    expect(find.text('abode'), findsNothing);
  });

  testWidgets('saved words survive a restart and come back later', (t) async {
    study.learn('sensible');
    study.learn('amiable');
    final again = StudyList();
    await again.load();
    expect(again.words.keys, ['amiable', 'sensible']);

    await show(t, const StudyPage());
    expect(find.textContaining('2 to review now'), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await t.tap(find.text('I know this'));
      await t.pumpAndSettle();
    }
    expect(find.textContaining('0 to review now'), findsOneWidget);
    expect(find.text('I know this'), findsNothing);

    DateTime after(int days) =>
        DateTime.now().add(Duration(days: days, minutes: 1));
    expect(study.due(after(1)), hasLength(2));
    study.remembered('amiable');
    expect(study.due(after(1)), ['sensible']);
    expect(study.due(after(3)), hasLength(2));
  });

  testWidgets('a sentence opens in its chapter and the place is kept', (
    t,
  ) async {
    await show(t, const Results('universally acknowledged'));
    final source = find.textContaining('Pride and Prejudice, Chapter 1,');
    await t.ensureVisible(source);
    await t.tap(source);
    await t.pumpAndSettle();
    expect(find.byType(Reader), findsOneWidget);
    expect(find.textContaining('My dear Mr. Bennet'), findsWidgets);
    await t.timedDrag(
      find.byType(CustomScrollView).last,
      const Offset(0, -500),
      const Duration(milliseconds: 300),
    );
    await t.pumpAndSettle();
    final (b, c, p) = place.value!;
    expect((engine.books[b].title, c), ('Pride and Prejudice', 0));
    expect(p, greaterThan(0));
    place.value = null;
    await loadPlace();
    expect(place.value, (b, c, p));
  });

  testWidgets('a chapter opens part way through and scrolls back', (t) async {
    await show(t, const Reader(1, 0, par: 12));
    expect(find.textContaining('It is a truth universally'), findsNothing);
    await t.fling(find.byType(CustomScrollView), const Offset(0, 3000), 5000);
    await t.pumpAndSettle();
    expect(find.textContaining('It is a truth universally'), findsOneWidget);
  });

  test('every day has a word that is in the books', () {
    final seen = {
      for (var d = 0; d < 60; d++)
        engine.wordOfTheDay(DateTime(2027, 1, 1 + d)),
    };
    expect(seen, hasLength(60));
    expect(seen.every(engine.has), isTrue);
  });
}
