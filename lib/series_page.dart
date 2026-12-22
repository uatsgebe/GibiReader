import 'package:flutter/material.dart';

import 'comic.dart';
import 'comic_carousel.dart';
import 'comic_detail_dialog.dart';
import 'library_service.dart';

/// "Ver mais" de uma série/saga: edições principais e tie-ins.
class SeriesPage extends StatelessWidget {
  final LibraryService library;
  final String name;
  const SeriesPage({super.key, required this.library, required this.name});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: library,
      builder: (context, _) {
        final group = library.groupByName(name);
        return Scaffold(
          appBar: AppBar(title: Text(name)),
          body: group == null
              ? const Center(child: Text('Nenhuma revista nesta série.'))
              : ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    if (group.mains.isNotEmpty) ...[
                      const _Title('Edições principais'),
                      _ComicGrid(library: library, comics: group.mains),
                    ],
                    if (group.tieIns.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      const _Title('Tie-Ins'),
                      _ComicGrid(library: library, comics: group.tieIns),
                    ],
                  ],
                ),
        );
      },
    );
  }
}

class _Title extends StatelessWidget {
  final String text;
  const _Title(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: Theme.of(context).textTheme.titleLarge),
      );
}

class _ComicGrid extends StatelessWidget {
  final LibraryService library;
  final List<Comic> comics;
  const _ComicGrid({required this.library, required this.comics});

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 130,
        childAspectRatio: 0.5,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemCount: comics.length,
      itemBuilder: (_, i) {
        final c = comics[i];
        return GestureDetector(
          onTap: () => showComicDetail(context, library, c),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: ComicCover(comic: c)),
              const SizedBox(height: 4),
              Text(
                c.editionLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        );
      },
    );
  }
}
