import 'package:flutter/material.dart';

import 'comic.dart';
import 'comic_carousel.dart';
import 'comic_form_dialog.dart';
import 'library_service.dart';
import 'reader_page.dart';

/// Pop-up que aparece ao tocar em uma capa.
Future<void> showComicDetail(
  BuildContext context,
  LibraryService lib,
  Comic comic,
) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => ListenableBuilder(
      listenable: lib, // atualiza o coração na hora
      builder: (ctx, _) {
        final theme = Theme.of(ctx);
        return Dialog(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Barra superior: favoritar, editar, apagar
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Favoritar',
                      icon: Icon(
                        comic.isFavorite
                            ? Icons.favorite
                            : Icons.favorite_border,
                        color:
                            comic.isFavorite ? theme.colorScheme.primary : null,
                      ),
                      onPressed: () => lib.toggleFavorite(comic),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Editar',
                      icon: const Icon(Icons.edit),
                      onPressed: () async {
                        Navigator.pop(ctx);
                        if (!context.mounted) return;
                        await showDialog<bool>(
                          context: context,
                          barrierDismissible: false,
                          builder: (_) =>
                              ComicFormDialog(lib: lib, editing: comic),
                        );
                      },
                    ),
                    IconButton(
                      tooltip: 'Apagar',
                      icon: const Icon(Icons.delete),
                      onPressed: () async {
                        Navigator.pop(ctx);
                        if (!context.mounted) return;
                        await _confirmDelete(context, lib, comic);
                      },
                    ),
                  ],
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: AspectRatio(
                    aspectRatio: 2 / 3,
                    child: ComicCover(comic: comic),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  comic.title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  comic.series,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
                Text(
                  'Edição ${comic.editionLabel}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              ReaderPage(comic: comic, library: lib),
                        ),
                      );
                    },
                    child: const Text('Abrir'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

Future<void> _confirmDelete(
    BuildContext context, LibraryService lib, Comic comic) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Apagar revista?'),
      content: Text('"${comic.title}" será removida do aparelho.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Apagar')),
      ],
    ),
  );
  if (ok == true) await lib.delete(comic);
}
