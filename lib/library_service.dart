import 'package:flutter_rar/flutter_rar.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'comic.dart';

class LibraryService {
  late Directory _root;
  late File _indexFile;
  List<Comic> comics = [];

  static const _imageExts = {'.jpg', '.jpeg', '.png', '.webp', '.gif'};

  Future<void> init() async {
    final docs = await getApplicationDocumentsDirectory();
    _root = Directory(p.join(docs.path, 'comics'))..createSync(recursive: true);
    _indexFile = File(p.join(docs.path, 'library.json'));
    if (await _indexFile.exists()) {
      final list = jsonDecode(await _indexFile.readAsString()) as List;
      comics = list
          .map((e) => Comic.fromJson(e as Map<String, dynamic>, _root.path))
          .toList();
    }
  }

  Future<void> _save() => _indexFile
      .writeAsString(jsonEncode(comics.map((c) => c.toJson()).toList()));

  /// Importa um .cbr/.cbz: extrai, ordena as páginas e adiciona à biblioteca.
  Future<Comic> importFile(String srcPath) async {
    final id = DateTime.now().millisecondsSinceEpoch.toString();
    final dest = Directory(p.join(_root.path, id))..createSync(recursive: true);

    try {
      await _extract(srcPath, dest.path);
      final pages = _listPages(dest);
      if (pages.isEmpty) {
        throw Exception('Nenhuma imagem encontrada no arquivo.');
      }
      final comic = Comic(
        id: id,
        title: p.basenameWithoutExtension(srcPath),
        pages: pages,
        dir: dest.path,
      );
      comics.add(comic);
      await _save();
      return comic;
    } catch (e) {
      if (dest.existsSync()) dest.deleteSync(recursive: true);
      rethrow;
    }
  }

  /// Muitos ".cbr" na verdade são ZIP renomeado (e vice-versa), então
  /// decidimos pelos primeiros bytes do arquivo, não pela extensão.
  Future<void> _extract(String src, String out) async {
    final raf = await File(src).open();
    final header = await raf.read(4);
    await raf.close();

    final isZip = header.length >= 2 && header[0] == 0x50 && header[1] == 0x4B; // "PK"
    final isRar = header.length >= 4 &&
        header[0] == 0x52 && header[1] == 0x61 && header[2] == 0x72 && header[3] == 0x21; // "Rar!"

    if (isZip) {
      // Roda em outro isolate para não travar a interface.
      await Isolate.run(() => extractFileToDisk(src, out));
    } else if (isRar) {
      final result = await FlutterRar.extract(
        rarFilePath: src,
        destinationPath: out,
      );
      if (!result.success) {
        throw Exception('Falha ao extrair o RAR: ${result.message}');
      }
    } else {
      throw Exception('Formato não suportado (esperado CBR ou CBZ).');
    }
  }

  List<String> _listPages(Directory dir) {
    final files = dir
        .listSync(recursive: true)
        .whereType<File>()
        .map((f) => p.relative(f.path, from: dir.path))
        .where((rel) =>
            _imageExts.contains(p.extension(rel).toLowerCase()) &&
            !rel.contains('__MACOSX') &&
            !p.basename(rel).startsWith('.'))
        .toList();
    files.sort(naturalCompare);
    return files;
  }

  Future<void> rename(Comic comic, String newTitle) async {
    comic.title = newTitle.trim().isEmpty ? comic.title : newTitle.trim();
    await _save();
  }

  Future<void> delete(Comic comic) async {
    comics.remove(comic);
    final d = Directory(comic.dir);
    if (d.existsSync()) await d.delete(recursive: true);
    await _save();
  }
}

/// Ordenação "natural": 2.jpg vem antes de 10.jpg, e 000.jpg antes de 000a.jpg.
int naturalCompare(String a, String b) {
  final re = RegExp(r'(\d+)|(\D+)');
  final ta = re.allMatches(a.toLowerCase()).map((m) => m[0]!).toList();
  final tb = re.allMatches(b.toLowerCase()).map((m) => m[0]!).toList();
  final n = ta.length < tb.length ? ta.length : tb.length;

  for (var i = 0; i < n; i++) {
    final x = ta[i], y = tb[i];
    final xd = int.tryParse(x), yd = int.tryParse(y);
    final c = (xd != null && yd != null) ? xd.compareTo(yd) : x.compareTo(y);
    if (c != 0) return c;
  }
  return ta.length.compareTo(tb.length);
}
