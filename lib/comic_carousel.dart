import 'dart:io';

import 'package:flutter/material.dart';

import 'comic.dart';

/// Capa de uma revista, com um ícone no lugar se a imagem não puder ser lida.
class ComicCover extends StatelessWidget {
  final Comic comic;
  const ComicCover({super.key, required this.comic});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Image.file(
        File(comic.coverPath),
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        cacheWidth: 400, // miniatura leve na memória
        errorBuilder: (_, __, ___) => Container(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: const Icon(Icons.menu_book),
        ),
      ),
    );
  }
}

/// Fileira de capas que desliza para o lado.
class ComicCarousel extends StatelessWidget {
  final List<Comic> comics;
  final void Function(Comic) onTap;

  /// Widget opcional embaixo da capa (barra de progresso, número da edição...).
  /// Deve ter no máximo ~30 de altura.
  final Widget Function(Comic)? footer;
  final double coverWidth;

  const ComicCarousel({
    super.key,
    required this.comics,
    required this.onTap,
    this.footer,
    this.coverWidth = 120,
  });

  @override
  Widget build(BuildContext context) {
    final coverHeight = coverWidth * 1.5;
    return SizedBox(
      height: coverHeight + (footer != null ? 40 : 0),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: comics.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          final comic = comics[i];
          return GestureDetector(
            onTap: () => onTap(comic),
            child: SizedBox(
              width: coverWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: coverHeight,
                    child: ComicCover(comic: comic),
                  ),
                  if (footer != null) ...[
                    const SizedBox(height: 6),
                    footer!(comic),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
