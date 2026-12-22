import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_rar/flutter_rar.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'comic.dart';

/// Arquivo já extraído, mas ainda não salvo na biblioteca
/// (o usuário está preenchendo o formulário).
class ImportDraft {
  final String id;
  final String dir;
  final List<String> pages;
  final String suggestedTitle;
  ImportDraft(this.id, this.dir, this.pages, this.suggestedTitle);
}

class LibraryService extends ChangeNotifier {
  late Directory _root;
  late File _indexFile;
  final List<Comic> comics = [];

  static const _imageExts = {'.jpg', '.jpeg', '.png', '.webp', '.gif'};

  Future<void> init() async {
    final docs = await getApplicationDocumentsDirectory();
    _root = Directory(p.join(docs.path, 'comics'))..createSync(recursive: true);
    _indexFile = File(p.join(docs.path, 'library.json'));
    if (await _indexFile.exists()) {
      final list = jsonDecode(await _indexFile.readAsString()) as List;
      comics.addAll(list
          .map((e) => Comic.fromJson(e as Map<String, dynamic>, _root.path)));
    }
  }

  Future<void> _save() => _indexFile
      .writeAsString(jsonEncode(comics.map((c) => c.toJson()).toList()));

  // ---------------------------------------------------------------- consultas

  List<Comic> get favorites => comics.where((c) => c.isFavorite).toList();

  /// Revistas com progresso salvo, da lida mais recentemente para a mais antiga.
  List<Comic> get continueReading {
    final list = comics.where((c) => c.progress != null).toList();
    final epoch = DateTime.fromMillisecondsSinceEpoch(0);
    list.sort((a, b) =>
        (b.lastReadAt ?? epoch).compareTo(a.lastReadAt ?? epoch));
    return list;
  }

  /// Todas as séries já cadastradas (para sugerir no campo "Série/Saga").
  List<String> get seriesNames => _distinct(comics.map((c) => c.series));

  /// Séries que têm edição principal (para o campo "Conexão" dos tie-ins).
  List<String> get mainSeriesNames =>
      _distinct(comics.where((c) => !c.isTieIn).map((c) => c.series));

  List<SeriesGroup> get seriesGroups {
    final names = _distinct([
      ...comics.where((c) => !c.isTieIn).map((c) => c.series),
      ...comics
          .where((c) => c.isTieIn && (c.connection ?? '').trim().isNotEmpty)
          .map((c) => c.connection!),
    ]);
    return names.map(groupByName).whereType<SeriesGroup>().toList();
  }

  SeriesGroup? groupByName(String name) {
    final k = _key(name);
    final mains = comics
        .where((c) => !c.isTieIn && _key(c.series) == k)
        .toList()
      ..sort(_byEdition);
    final ties = comics
        .where((c) => c.isTieIn && _key(c.connection ?? '') == k)
        .toList()
      ..sort(_byEdition);
    if (mains.isEmpty && ties.isEmpty) return null;
    return SeriesGroup(name, mains, ties);
  }

  String _key(String s) => s.trim().toLowerCase();

  int _byEdition(Comic a, Comic b) {
    final c = a.editionNumber.compareTo(b.editionNumber);
    return c != 0 ? c : naturalCompare(a.title, b.title);
  }

  List<String> _distinct(Iterable<String> names) {
    final seen = <String, String>{};
    for (final n in names) {
      final t = n.trim();
      if (t.isEmpty) continue;
      seen.putIfAbsent(_key(t), () => t);
    }
    return seen.values.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }

  // ----------------------------------------------------------------- escrita

  /// Extrai o arquivo para uma pasta própria, mas NÃO adiciona à biblioteca.
  /// O formulário decide depois entre [add] e [discardDraft].
  Future<ImportDraft> importFile(String srcPath) async {
    final id = DateTime.now().millisecondsSinceEpoch.toString();
    final dest = Directory(p.join(_root.path, id))..createSync(recursive: true);
    try {
      await _extract(srcPath, dest.path);
      final pages = _listPages(dest);
      if (pages.isEmpty) {
        throw Exception('Nenhuma imagem encontrada no arquivo.');
      }
      return ImportDraft(
          id, dest.path, pages, p.basenameWithoutExtension(srcPath));
    } catch (e) {
      if (dest.existsSync()) dest.deleteSync(recursive: true);
      rethrow;
    }
  }

  Future<void> discardDraft(ImportDraft draft) async {
    final d = Directory(draft.dir);
    if (d.existsSync()) await d.delete(recursive: true);
  }

  Future<void> add(Comic comic) async {
    comics.add(comic);
    await _save();
    notifyListeners();
  }

  Future<void> update(Comic comic) async {
    await _save();
    notifyListeners();
  }

  Future<void> toggleFavorite(Comic comic) async {
    comic.isFavorite = !comic.isFavorite;
    await update(comic);
  }

  Future<void> saveProgress(Comic comic, int page) async {
    comic.progress = page;
    comic.lastReadAt = DateTime.now();
    await update(comic);
  }

  Future<void> delete(Comic comic) async {
    comics.remove(comic);
    final d = Directory(comic.dir);
    if (d.existsSync()) await d.delete(recursive: true);
    await _save();
    notifyListeners();
  }

  /// Copia uma imagem escolhida pelo usuário para a pasta da revista.
  /// Devolve o nome do arquivo (relativo à pasta).
  Future<String> setCustomCover(String dir, String srcPath) async {
    for (final f in Directory(dir).listSync().whereType<File>()) {
      if (p.basename(f.path).startsWith('_cover_')) f.deleteSync();
    }
    // Nome único: evita o Flutter mostrar a imagem antiga em cache.
    final name =
        '_cover_${DateTime.now().millisecondsSinceEpoch}${p.extension(srcPath)}';
    await File(srcPath).copy(p.join(dir, name));
    return name;
  }

  // -------------------------------------------------------------- extração

  /// Decide ZIP ou RAR pelos primeiros bytes, não pela extensão.
  Future<void> _extract(String src, String out) async {
    final raf = await File(src).open();
    final header = await raf.read(4);
    await raf.close();

    final isZip =
        header.length >= 2 && header[0] == 0x50 && header[1] == 0x4B; // "PK"
    final isRar = header.length >= 4 &&
        header[0] == 0x52 &&
        header[1] == 0x61 &&
        header[2] == 0x72 &&
        header[3] == 0x21; // "Rar!"

    if (isZip) {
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
