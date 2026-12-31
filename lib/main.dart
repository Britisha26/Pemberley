import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'books.dart';
import 'engine.dart';
import 'glossary.dart';
import 'results.dart';
import 'study.dart';
import 'style.dart';

late final Engine engine;

/// Done once the books are indexed; the first screen shows before that.
final Future<void> ready = _open();

Future<void> _open() async {
  await study.load();
  final files = [
    for (final f in ['data', 'notes', 'meanings'])
      (await rootBundle.load('site/$f.js')).buffer.asUint8List(),
  ];
  engine = await _build(files);
  await loadPlace();
}

// On its own so that the isolate is sent the files and nothing else.
Future<Engine> _build(List<Uint8List> f) =>
    Isolate.run(() => Engine.fromSite(f[0], f[1], f[2]));

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  ready.ignore(); // Home shows any error
  LicenseRegistry.addLicense(() async* {
    for (final (name, file) in [
      ('WordNet 3.0', 'WORDNET-LICENSE.txt'),
      ('EB Garamond', 'assets/fonts/OFL-EB-Garamond.txt'),
      ('Cormorant Garamond', 'assets/fonts/OFL-Cormorant-Garamond.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks([
        name,
      ], await rootBundle.loadString(file));
    }
  });
  runApp(
    MaterialApp(
      title: 'Pemberley',
      debugShowCheckedModeBanner: false,
      theme: theme,
      home: const Home(),
    ),
  );
}

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int tab = 0;

  @override
  Widget build(BuildContext context) => AnnotatedRegion(
    value: SystemUiOverlayStyle.light,
    child: FutureBuilder(
      future: ready,
      builder: (context, books) {
        final open =
            books.connectionState == ConnectionState.done && !books.hasError;
        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: IndexedStack(
              index: tab,
              children: [
                if (open)
                  Results(
                    engine.wordOfTheDay(DateTime.now()),
                    header: const Masthead(),
                  )
                else
                  ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      const Masthead(),
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          books.hasError
                              ? 'The books could not be opened. Please install the app again.'
                              : 'Opening the ten books…',
                          style: soft,
                        ),
                      ),
                    ],
                  ),
                if (open) const BooksPage() else const SizedBox(),
                if (open) const Glossary() else const SizedBox(),
                if (open) const StudyPage() else const SizedBox(),
              ],
            ),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (i) => setState(() => tab = i),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.search),
                label: 'Sentences',
              ),
              NavigationDestination(
                icon: Icon(Icons.menu_book_outlined),
                label: 'Books',
              ),
              NavigationDestination(
                icon: Icon(Icons.sort_by_alpha),
                label: 'Glossary',
              ),
              NavigationDestination(
                icon: Icon(Icons.bookmark_outline),
                label: 'Study list',
              ),
            ],
          ),
        );
      },
    ),
  );
}

/// The blossoms, the name and the search box.
class Masthead extends StatelessWidget {
  const Masthead({super.key});

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Container(
        height: 270,
        width: double.infinity,
        foregroundDecoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x000F1110), page],
            stops: [.4, 1],
          ),
        ),
        child: Image.asset(
          'assets/flowers.jpg',
          fit: BoxFit.cover,
          alignment: const Alignment(.64, 0),
          excludeFromSemantics: true,
        ),
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(20, 176, 20, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text('Pemberley', style: title.copyWith(fontSize: 50)),
            ),
            const SizedBox(height: 6),
            ConstrainedBox(
              // Breaks the line in the middle instead of leaving one word over.
              constraints: const BoxConstraints(maxWidth: 270),
              child: Text(
                'Where Miss Austen’s parlance may be sought and found',
                style: body.copyWith(
                  fontStyle: FontStyle.italic,
                  color: gold,
                  height: 1.35,
                ),
              ),
            ),
            const SizedBox(height: 20),
            const SearchBox(),
          ],
        ),
      ),
    ],
  );
}
