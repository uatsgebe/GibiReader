import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'comic.dart';
import 'library_service.dart';
import 'reader_page.dart';

class HomePage extends StatefulWidget {
  final LibraryService library;
  const HomePage({super.key, required this.library});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  LibraryService get lib => widget.library;

  Future<void> _addComic() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['cbr', 'cbz'],
    );
    final path = file?.path;
    if (path == null) return; // usuário cancelou
    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      await lib.importFile(path);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao importar: $e')),
        );
      }
    } finally {
      if (mounted) Navigator.of(context).pop(); // fecha o loading
      if (mounted) setState(() {});
    }
  }

  void _showComicDialog(Comic comic) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Barra superior: editar + deletar
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit),
                    tooltip: 'Editar',
                    onPressed: () {
                      Navigator.pop(ctx);
                      _editTitle(comic);
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete),
                    tooltip: 'Deletar',
                    onPressed: () {
                      Navigator.pop(ctx);
                      _confirmDelete(comic);
                    },
                  ),
                ],
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 340),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.file(File(comic.coverPath), fit: BoxFit.contain),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                comic.title,
                textAlign: TextAlign.center,
                style: Theme.of(ctx).textTheme.titleMedium,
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
                        builder: (_) => ReaderPage(comic: comic),
                      ),
                    );
                  },
                  child: const Text('Abrir'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _editTitle(Comic comic) async {
    final controller = TextEditingController(text: comic.title);
    final newTitle = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Editar título'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text),
              child: const Text('Salvar')),
        ],
      ),
    );
    if (newTitle != null) {
      await lib.rename(comic, newTitle);
      setState(() {});
    }
  }

  Future<void> _confirmDelete(Comic comic) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Deletar revista?'),
        content: Text('"${comic.title}" será removida do aparelho.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Deletar')),
        ],
      ),
    );
    if (ok == true) {
      await lib.delete(comic);
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final comics = lib.comics;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Minha Biblioteca'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Adicionar',
            onPressed: _addComic,
          ),
        ],
      ),
      body: comics.isEmpty
          ? const Center(child: Text('Toque em + para adicionar um .cbr'))
          : GridView.builder(
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 160,
                childAspectRatio: 0.66,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: comics.length,
              itemBuilder: (_, i) {
                final comic = comics[i];
                return GestureDetector(
                  onTap: () => _showComicDialog(comic),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Image.file(
                      File(comic.coverPath),
                      fit: BoxFit.cover,
                      cacheWidth: 400, // miniatura leve na memória
                    ),
                  ),
                );
              },
            ),
    );
  }
}
