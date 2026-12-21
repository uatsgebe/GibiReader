import 'dart:io';

import 'package:flutter/material.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';

import 'comic.dart';

class ReaderPage extends StatefulWidget {
  final Comic comic;
  const ReaderPage({super.key, required this.comic});

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  late final PageController _controller = PageController();
  int _current = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final comic = widget.comic;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Zoom com pinça/duplo toque + deslizar entre páginas (igual galeria).
          // Com a página ampliada, o arrastar move a imagem; ao chegar na borda,
          // o gesto passa para o PageView e troca de página.
          PhotoViewGallery.builder(
            pageController: _controller,
            itemCount: comic.pages.length,
            onPageChanged: (i) => setState(() => _current = i),
            backgroundDecoration: const BoxDecoration(color: Colors.black),
            builder: (context, index) {
              return PhotoViewGalleryPageOptions(
                imageProvider: FileImage(File(comic.pagePath(index))),
                minScale: PhotoViewComputedScale.contained,
                maxScale: PhotoViewComputedScale.covered * 4,
                initialScale: PhotoViewComputedScale.contained,
                filterQuality: FilterQuality.high,
              );
            },
            loadingBuilder: (_, __) =>
                const Center(child: CircularProgressIndicator()),
          ),

          // Botão sair (X)
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Align(
                alignment: Alignment.topRight,
                child: IconButton.filledTonal(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ),
          ),

          // Contador de páginas
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text('${_current + 1} / ${comic.pages.length}'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
