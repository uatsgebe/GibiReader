import 'package:flutter/material.dart';

import 'comic.dart';
import 'comic_carousel.dart';
import 'comic_detail_dialog.dart';
import 'comic_form_dialog.dart';
import 'library_service.dart';
import 'series_page.dart';

class HomePage extends StatelessWidget {
  final LibraryService library;
  const HomePage({super.key, required this.library});

  Future<void> _addComic(BuildContext context) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ComicFormDialog(lib: library),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Minha Biblioteca'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Adicionar revista',
            onPressed: () => _addComic(context),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: library,
        builder: (context, _) {
          if (library.comics.isEmpty) {
            return const Center(
              child: Text('Toque em + para adicionar uma revista'),
            );
          }

          final reading = library.continueReading;
          final favorites = library.favorites;
          final groups = library.seriesGroups;
          void open(Comic c) => showComicDetail(context, library, c);

          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              if (reading.isNotEmpty) ...[
                const _SectionTitle('Continuar lendo'),
                ComicCarousel(
                  comics: reading,
                  onTap: open,
                  footer: (c) => ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: c.progressFraction,
                      minHeight: 5,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              if (favorites.isNotEmpty) ...[
                const _SectionTitle('Favoritas'),
                ComicCarousel(comics: favorites, onTap: open),
                const SizedBox(height: 16),
              ],
              if (groups.isNotEmpty) ...[
                const _SectionTitle('Séries / Sagas'),
                for (final g in groups) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            g.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => SeriesPage(
                                  library: library, name: g.name),
                            ),
                          ),
                          child: const Text('Ver mais'),
                        ),
                      ],
                    ),
                  ),
                  ComicCarousel(
                    comics: g.preview,
                    onTap: open,
                    footer: (c) => Text(
                      c.editionLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ],
          );
        },
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Text(text, style: Theme.of(context).textTheme.titleLarge),
    );
  }
}
