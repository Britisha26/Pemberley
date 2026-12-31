import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pemberley/engine.dart';

void main() {
  final x = jsonDecode(File('test/expected.json').readAsStringSync());
  final e = Engine.fromSite(
    File('site/data.js').readAsBytesSync(),
    File('site/notes.js').readAsBytesSync(),
    File('site/meanings.js').readAsBytesSync(),
  );

  test('reads the same books, notes and meanings as the website', () {
    expect(e.sents.length, x['sentences']);
    expect(e.words.length, x['words']);
    expect(e.words.fold(0, (t, w) => t + w.count), x['total']);
    expect(e.words.where((w) => w.name).length, x['names']);
    expect(e.notes, x['notes']);
    expect(e.meanings.length, x['meanings']);
    expect(e.sents.map((s) => s.number).join(' '), x['numbers']);
  });

  test('finds what the website finds', () {
    for (final w in x['each']) {
      final word = w['word'] as String;
      expect(e.get(word).count, w['count'], reason: word);
      expect(e.linesWith([word]).length, w['lines'], reason: word);
      expect(e.get(word).name, w['name'], reason: word);
      expect(e.forms(word)..sort(), w['forms'], reason: word);
    }
    for (final p in x['phrases']) {
      final found = e.phrase((p['words'] as List).cast());
      expect(found.count, p['count'], reason: '$p');
      expect(found.lines.length, p['lines'], reason: '$p');
    }
    (x['matching'] as Map).forEach((p, w) => expect(e.matching(p), w));
    (x['near'] as Map).forEach((p, w) => expect(e.near(p), w));
  });
}
