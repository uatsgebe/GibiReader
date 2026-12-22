import 'dart:io';

import 'package:flutter/material.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';

import 'comic.dart';
import 'library_service.dart';

class ReaderPage extends StatefulWidget {
  final Comic comic;
  final LibraryService library;
  const ReaderPage({super.key, required this.comic, required this.library});

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  late int _current;
  late final PageController _controller;

  Comic get comic => widget.comic;

  @override
  void initState() {
    super.initState();
    // Retoma de onde parou (progresso salvo), ou começa na capa.
    _current = (comic.progress ?? 0).clamp(0, comic.pages.length - 1);
    _controller = PageController(initialPage: _current);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _precacheNext(int index) {
    if (index + 1 < comic.pages.length) {
      precacheImage(FileImage(File(comic.pagePath(index + 1))), context);
    }
  }

  /// Botão de marcador: grava a página atual como progresso na hora.
  Future<void> _mark() async {
    await widget.library.saveProgress(comic, _current);
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        duration: const Duration(seconds: 2),
        content: Text('Página ${_current + 1} marcada'),
      ));
  }

  /// Botão X e botão voltar do celular.
  /// Só pergunta se a página atual for diferente do progresso salvo
  /// (para não perguntar à toa). Para perguntar SEMPRE, troque a condição
  /// abaixo por `if (true)`.
  Future<void> _exit() async {
    final saved = comic.progress ?? 0;
    if (_current != saved) {
      final yes = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('Deseja salvar seu progresso?'),
          content: Text('Você está na página ${_current + 1}.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Não')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Sim')),
          ],
        ),
      );
      if (yes == true) await widget.library.saveProgress(comic, _current);
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final marked = comic.progress == _current;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exit();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            // reverse: true no mangá -> lê da direita para a esquerda
            PhotoViewGallery.builder(
              pageController: _controller,
              reverse: comic.isManga,
              itemCount: comic.pages.length,
              onPageChanged: (i) {
                setState(() => _current = i);
                _precacheNext(i);
              },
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

            // Barra superior: marcador (esquerda) e sair (direita)
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: [
                    IconButton.filledTonal(
                      tooltip: 'Marcar página',
                      icon: Icon(
                          marked ? Icons.bookmark : Icons.bookmark_border),
                      onPressed: _mark,
                    ),
                    const Spacer(),
                    IconButton.filledTonal(
                      tooltip: 'Sair',
                      icon: const Icon(Icons.close),
                      onPressed: _exit,
                    ),
                  ],
                ),
              ),
            ),

            // Página atual / total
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
      ),
    );
  }
}
