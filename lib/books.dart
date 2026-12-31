import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'main.dart';
import 'results.dart';
import 'style.dart';

/// Where the reader stopped: book, chapter, paragraph.
final place = ValueNotifier<(int, int, int)?>(null);
final _store = SharedPreferencesAsync();

/// Call once the books are open.
Future<void> loadPlace() async {
  final saved = await _store.getString('place');
  if (saved == null) return;
  final [b as int, c as int, p as int] = jsonDecode(saved) as List;
  if (b < engine.books.length && c < engine.books[b].chapters.length) {
    place.value = (b, c, p);
  }
}

void _open(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

class BooksPage extends StatelessWidget {
  const BooksPage({super.key});

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: ListView(
      padding: const EdgeInsets.symmetric(vertical: 20),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
          child: Semantics(
            header: true,
            child: const Text('Books', style: title),
          ),
        ),
        ValueListenableBuilder(
          valueListenable: place,
          builder: (context, at, _) {
            if (at == null) return const SizedBox();
            final (b, c, p) = at;
            final book = engine.books[b];
            return Card(
              color: deep,
              margin: const EdgeInsets.fromLTRB(20, 0, 20, 14),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                title: const Text('Continue reading', style: body),
                subtitle: Text(
                  '${book.title}, ${book.chapters[c].name}',
                  style: soft,
                ),
                trailing: const Icon(Icons.arrow_forward, color: gold),
                onTap: () => _open(context, Reader(b, c, par: p)),
              ),
            );
          },
        ),
        for (final (b, book) in engine.books.indexed) ...[
          const Divider(),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
            title: Text(book.title, style: body.copyWith(fontSize: 21)),
            subtitle: Text(count(book.chapters.length, 'chapter'), style: soft),
            onTap: () => _open(context, _Chapters(b)),
          ),
        ],
      ],
    ),
  );
}

class _Chapters extends StatelessWidget {
  const _Chapters(this.book);
  final int book;

  @override
  Widget build(BuildContext context) {
    final b = engine.books[book];
    return Scaffold(
      appBar: AppBar(title: Text(b.title, style: title.copyWith(fontSize: 26))),
      body: ListView.separated(
        itemCount: b.chapters.length,
        separatorBuilder: (_, _) => const Divider(),
        itemBuilder: (context, c) => ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          title: Text(b.chapters[c].name, style: body),
          onTap: () => _open(context, Reader(book, c)),
        ),
      ),
    );
  }
}

/// One chapter, opened at paragraph [par], with [sentence] marked if given.
class Reader extends StatefulWidget {
  const Reader(
    this.book,
    this.chapter, {
    super.key,
    this.par = 0,
    this.sentence,
  });
  final int book, chapter, par;
  final String? sentence;

  @override
  State<Reader> createState() => _ReaderState();
}

class _ReaderState extends State<Reader> {
  late final book = engine.books[widget.book];
  late final pars = book.chapters[widget.chapter].pars;
  late final start = widget.par.clamp(0, pars.length - 1);
  late final keys = [for (final _ in pars) GlobalKey()];
  final from = GlobalKey();

  @override
  void initState() {
    super.initState();
    // After this frame, because the Books page listens and may be building.
    WidgetsBinding.instance.addPostFrameCallback((_) => keep(start));
  }

  void keep(int par) {
    place.value = (widget.book, widget.chapter, par);
    _store.setString('place', jsonEncode([widget.book, widget.chapter, par]));
  }

  /// Remembers the first paragraph still on screen.
  bool stopped(ScrollEndNotification end) {
    final top = (end.context!.findRenderObject()! as RenderBox)
        .localToGlobal(Offset.zero)
        .dy;
    for (final (i, key) in keys.indexed) {
      final box = key.currentContext?.findRenderObject() as RenderBox?;
      if (box == null) continue;
      if (box.localToGlobal(Offset(0, box.size.height)).dy > top) {
        keep(i);
        break;
      }
    }
    return false;
  }

  void turn(int by) => Navigator.of(context).pushReplacement(
    MaterialPageRoute<void>(
      builder: (_) => Reader(widget.book, widget.chapter + by),
    ),
  );

  Widget paragraph(int i) => Padding(
    key: keys[i],
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
    child: Text.rich(
      TextSpan(
        children: [
          for (final s in pars[i])
            TextSpan(
              text: '$s ',
              style: i == widget.par && s == widget.sentence
                  ? const TextStyle(backgroundColor: deep)
                  : null,
            ),
        ],
      ),
      style: book.chapters[widget.chapter].titles.contains(i)
          ? title.copyWith(fontSize: 26)
          : body.copyWith(fontSize: 20),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        '${book.title}, ${book.chapters[widget.chapter].name}',
        style: body,
      ),
    ),
    body: NotificationListener(
      onNotification: stopped,
      child: Lookup(
        // Everything before [from] is laid out upwards, so the page opens
        // at the right paragraph without measuring the ones above it.
        child: CustomScrollView(
          center: from,
          slivers: [
            SliverList.builder(
              itemCount: start,
              itemBuilder: (_, i) => paragraph(start - 1 - i),
            ),
            SliverPadding(
              key: from,
              padding: const EdgeInsets.only(top: 12),
              sliver: SliverList.builder(
                itemCount: pars.length - start,
                itemBuilder: (_, i) => paragraph(start + i),
              ),
            ),
            SliverToBoxAdapter(
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  child: Wrap(
                    spacing: 12,
                    children: [
                      if (widget.chapter > 0)
                        OutlinedButton(
                          onPressed: () => turn(-1),
                          child: const Text('Previous chapter'),
                        ),
                      if (widget.chapter + 1 < book.chapters.length)
                        OutlinedButton(
                          onPressed: () => turn(1),
                          child: const Text('Next chapter'),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
