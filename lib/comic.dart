import 'package:path/path.dart' as p;

/// Gêneros disponíveis no formulário.
const kGenres = [
  'Super-Heróis',
  'Ação e Aventura',
  'Ficção Científica',
  'Fantasia',
  'Terror e Suspense',
  'Drama',
  'Paródia',
  'Policial',
  'Romance',
  'Mulheres',
  'Infantil',
  'Tie-in',
  'Outros',
];

const kTieIn = 'Tie-in';
const kMainEdition = 'Edição Principal';

enum ComicType {
  hq('HQ'),
  manga('Mangá');

  final String label;
  const ComicType(this.label);
}

class Comic {
  final String id;
  String title;
  String series;
  String edition;
  ComicType type;
  List<String> genres;

  /// Série/saga principal à qual um tie-in pertence (null nas edições principais).
  String? connection;
  String publisher;
  bool isFavorite;

  /// Nome do arquivo da capa, relativo à pasta da revista.
  /// Se for null, a capa é a primeira página.
  String? cover;

  /// Páginas já ordenadas, caminhos RELATIVOS à pasta da revista.
  final List<String> pages;

  /// Índice (0-based) da página salva como progresso. Null = nunca lida.
  int? progress;
  DateTime? lastReadAt;

  /// Pasta da revista (preenchida ao carregar).
  String dir;

  Comic({
    required this.id,
    required this.title,
    required this.series,
    required this.edition,
    required this.type,
    required this.pages,
    required this.dir,
    this.genres = const [],
    this.connection,
    this.publisher = '',
    this.isFavorite = false,
    this.cover,
    this.progress,
    this.lastReadAt,
  });

  bool get isTieIn => genres.contains(kTieIn);
  bool get isManga => type == ComicType.manga;

  String get connectionLabel =>
      isTieIn ? (connection ?? '—') : kMainEdition;

  String pagePath(int index) => p.join(dir, pages[index]);

  String get coverPath => p.join(dir, cover ?? pages.first);

  /// "1" vira "#1"; textos como "#0" ou "Anual 2" ficam como foram digitados.
  String get editionLabel {
    final e = edition.trim();
    return RegExp(r'^\d+$').hasMatch(e) ? '#$e' : e;
  }

  /// Número usado para ordenar edições dentro de uma série.
  int get editionNumber {
    final m = RegExp(r'\d+').firstMatch(edition);
    return m == null ? 1 << 30 : int.parse(m[0]!);
  }

  double get progressFraction {
    if (progress == null || pages.isEmpty) return 0;
    return ((progress! + 1) / pages.length).clamp(0.0, 1.0);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'series': series,
        'edition': edition,
        'type': type.name,
        'genres': genres,
        'connection': connection,
        'publisher': publisher,
        'isFavorite': isFavorite,
        'cover': cover,
        'pages': pages,
        'progress': progress,
        'lastReadAt': lastReadAt?.toIso8601String(),
      };

  /// Revistas salvas na versão 1 não têm série/edição/tipo: usamos valores
  /// padrão para elas continuarem funcionando (você pode editar depois).
  factory Comic.fromJson(Map<String, dynamic> json, String rootPath) {
    final id = json['id'] as String;
    final title = json['title'] as String;
    return Comic(
      id: id,
      title: title,
      series: (json['series'] as String?) ?? title,
      edition: (json['edition'] as String?) ?? '1',
      type: json['type'] == 'manga' ? ComicType.manga : ComicType.hq,
      genres: List<String>.from((json['genres'] as List?) ?? const []),
      connection: json['connection'] as String?,
      publisher: (json['publisher'] as String?) ?? '',
      isFavorite: (json['isFavorite'] as bool?) ?? false,
      cover: json['cover'] as String?,
      pages: List<String>.from(json['pages'] as List),
      progress: json['progress'] as int?,
      lastReadAt: DateTime.tryParse((json['lastReadAt'] as String?) ?? ''),
      dir: p.join(rootPath, id),
    );
  }
}

/// Uma série/saga com suas edições principais e seus tie-ins.
class SeriesGroup {
  final String name;
  final List<Comic> mains;
  final List<Comic> tieIns;
  SeriesGroup(this.name, this.mains, this.tieIns);

  /// O que aparece no carrossel da home: só as principais.
  /// (Se a saga só tiver tie-ins cadastrados, mostramos eles para não sumir.)
  List<Comic> get preview => mains.isNotEmpty ? mains : tieIns;
}
