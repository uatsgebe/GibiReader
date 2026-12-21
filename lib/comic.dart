import 'package:path/path.dart' as p;

class Comic {
  final String id;
  String title;

  /// Caminhos das páginas RELATIVOS à pasta da revista, já ordenados.
  /// (relativo porque no iOS o caminho absoluto do app muda entre atualizações)
  final List<String> pages;

  /// Pasta raiz onde a revista foi extraída (preenchida ao carregar).
  String dir;

  Comic({
    required this.id,
    required this.title,
    required this.pages,
    required this.dir,
  });

  String pagePath(int index) => p.join(dir, pages[index]);

  /// A primeira imagem na ordem natural (000.jpg) é a capa.
  String get coverPath => pagePath(0);

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'pages': pages,
      };

  factory Comic.fromJson(Map<String, dynamic> json, String rootPath) {
    final id = json['id'] as String;
    return Comic(
      id: id,
      title: json['title'] as String,
      pages: List<String>.from(json['pages'] as List),
      dir: p.join(rootPath, id),
    );
  }
}
