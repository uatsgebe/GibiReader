import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import 'comic.dart';
import 'library_service.dart';

/// Pop-up usado para ADICIONAR (editing == null) ou EDITAR uma revista.
/// Fecha com `true` se salvou.
class ComicFormDialog extends StatefulWidget {
  final LibraryService lib;
  final Comic? editing;
  const ComicFormDialog({super.key, required this.lib, this.editing});

  @override
  State<ComicFormDialog> createState() => _ComicFormDialogState();
}

class _ComicFormDialogState extends State<ComicFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _series = TextEditingController();
  final _edition = TextEditingController();
  final _publisher = TextEditingController();
  final _connection = TextEditingController();

  ImportDraft? _draft; // arquivo importado, ainda não salvo
  ComicType? _type;
  List<String> _genres = [];
  bool _favorite = false;
  String? _cover; // nome do arquivo, relativo à pasta da revista
  bool _busy = false;
  bool _typeError = false;
  bool _saved = false;

  bool get _isEditing => widget.editing != null;
  String? get _dir => widget.editing?.dir ?? _draft?.dir;
  String? get _coverPath =>
      (_dir == null || _cover == null) ? null : p.join(_dir!, _cover!);
  bool get _isTieIn => _genres.contains(kTieIn);

  @override
  void initState() {
    super.initState();
    final c = widget.editing;
    if (c != null) {
      _title.text = c.title;
      _series.text = c.series;
      _edition.text = c.edition;
      _publisher.text = c.publisher;
      _connection.text = c.connection ?? '';
      _type = c.type;
      _genres = List<String>.from(c.genres);
      _favorite = c.isFavorite;
      _cover = c.cover ?? c.pages.first;
    }
  }

  @override
  void dispose() {
    // Fechou sem salvar: apaga a pasta extraída para não sobrar lixo.
    if (!_saved && _draft != null) widget.lib.discardDraft(_draft!);
    _title.dispose();
    _series.dispose();
    _edition.dispose();
    _publisher.dispose();
    _connection.dispose();
    super.dispose();
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _import() async {
    final file = await FilePicker.pickFile();
    final path = file?.path;
    if (path == null || !mounted) return;

    setState(() => _busy = true);
    try {
      final draft = await widget.lib.importFile(path);
      if (!mounted) {
        await widget.lib.discardDraft(draft);
        return;
      }
      if (_draft != null) await widget.lib.discardDraft(_draft!);
      setState(() {
        _draft = draft;
        _cover = draft.pages.first;
        if (_title.text.trim().isEmpty) _title.text = draft.suggestedTitle;
      });
    } catch (e) {
      if (mounted) _snack('Erro ao importar: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeCover() async {
    final dir = _dir;
    if (dir == null) return;
    final file = await FilePicker.pickFile(type: FileType.image);
    final path = file?.path;
    if (path == null) return;
    final name = await widget.lib.setCustomCover(dir, path);
    if (mounted) setState(() => _cover = name);
  }

  Future<void> _pickGenres() async {
    final selected = Set<String>.from(_genres);
    final result = await showDialog<Set<String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Gêneros'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final g in kGenres)
                  CheckboxListTile(
                    dense: true,
                    title: Text(g),
                    value: selected.contains(g),
                    onChanged: (v) => setLocal(() {
                      if (v == true) {
                        selected.add(g);
                      } else {
                        selected.remove(g);
                      }
                    }),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, selected),
                child: const Text('OK')),
          ],
        ),
      ),
    );
    if (result != null) {
      setState(() => _genres = kGenres.where(result.contains).toList());
    }
  }

  Future<void> _save() async {
    setState(() => _typeError = _type == null);
    final valid = _formKey.currentState!.validate();
    if (!valid || _type == null) return;
    if (!_isEditing && _draft == null) {
      _snack('Importe um arquivo antes de salvar.');
      return;
    }

    final connection = _isTieIn ? _connection.text.trim() : null;

    if (_isEditing) {
      final c = widget.editing!;
      c.title = _title.text.trim();
      c.series = _series.text.trim();
      c.edition = _edition.text.trim();
      c.type = _type!;
      c.genres = _genres;
      c.connection = connection;
      c.publisher = _publisher.text.trim();
      c.isFavorite = _favorite;
      c.cover = _cover;
      await widget.lib.update(c);
    } else {
      final d = _draft!;
      await widget.lib.add(Comic(
        id: d.id,
        title: _title.text.trim(),
        series: _series.text.trim(),
        edition: _edition.text.trim(),
        type: _type!,
        genres: _genres,
        connection: connection,
        publisher: _publisher.text.trim(),
        isFavorite: _favorite,
        cover: _cover,
        pages: d.pages,
        dir: d.dir,
      ));
    }
    _saved = true;
    if (mounted) Navigator.pop(context, true);
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Obrigatório' : null;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heart = IconButton(
      tooltip: 'Favoritar',
      icon: Icon(
        _favorite ? Icons.favorite : Icons.favorite_border,
        color: _favorite ? theme.colorScheme.primary : null,
      ),
      onPressed: () => setState(() => _favorite = !_favorite),
    );

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Cabeçalho
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _isEditing ? 'Editar revista' : 'Adicionar revista',
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context, false),
                  ),
                ],
              ),
            ),
            if (_busy) const LinearProgressIndicator(),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Importar + favoritar
                      if (_isEditing)
                        Align(alignment: Alignment.centerRight, child: heart)
                      else
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _busy ? null : _import,
                                icon: const Icon(Icons.upload_file),
                                label: Text(_draft == null
                                    ? 'Importar arquivo'
                                    : 'Trocar arquivo'),
                              ),
                            ),
                            const SizedBox(width: 4),
                            heart,
                          ],
                        ),
                      const SizedBox(height: 12),

                      // Capa
                      Center(
                        child: SizedBox(
                          width: 140,
                          child: AspectRatio(
                            aspectRatio: 2 / 3,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: _coverPath == null
                                  ? Container(
                                      color: theme
                                          .colorScheme.surfaceContainerHighest,
                                      child: const Icon(Icons.menu_book,
                                          size: 48),
                                    )
                                  : Image.file(File(_coverPath!),
                                      fit: BoxFit.cover),
                            ),
                          ),
                        ),
                      ),
                      Center(
                        child: TextButton.icon(
                          onPressed:
                              (_dir == null || _busy) ? null : _changeCover,
                          icon: const Icon(Icons.image),
                          label: const Text('Alterar capa'),
                        ),
                      ),
                      const SizedBox(height: 8),

                      TextFormField(
                        controller: _title,
                        decoration: const InputDecoration(
                            labelText: 'Título*',
                            border: OutlineInputBorder()),
                        validator: _required,
                      ),
                      const SizedBox(height: 12),

                      _SuggestField(
                        controller: _series,
                        label: 'Série/Saga*',
                        options: widget.lib.seriesNames,
                        validator: _required,
                      ),
                      const SizedBox(height: 12),

                      TextFormField(
                        controller: _edition,
                        decoration: const InputDecoration(
                          labelText: 'Edição*',
                          hintText: 'Ex.: #0, #1, 2...',
                          border: OutlineInputBorder(),
                        ),
                        validator: _required,
                      ),
                      const SizedBox(height: 12),

                      // HQ ou Mangá
                      Text('Tipo*', style: theme.textTheme.labelLarge),
                      const SizedBox(height: 4),
                      SegmentedButton<ComicType>(
                        emptySelectionAllowed: true,
                        segments: [
                          for (final t in ComicType.values)
                            ButtonSegment(value: t, label: Text(t.label)),
                        ],
                        selected: _type == null ? {} : {_type!},
                        onSelectionChanged: (s) => setState(() {
                          _type = s.isEmpty ? null : s.first;
                          _typeError = false;
                        }),
                      ),
                      if (_typeError)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Escolha HQ ou Mangá',
                            style: theme.textTheme.bodySmall
                                ?.copyWith(color: theme.colorScheme.error),
                          ),
                        ),
                      const SizedBox(height: 16),

                      // Gêneros
                      Row(
                        children: [
                          Text('Gênero', style: theme.textTheme.labelLarge),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: _pickGenres,
                            icon: const Icon(Icons.add),
                            label: const Text('Adicionar'),
                          ),
                        ],
                      ),
                      if (_genres.isNotEmpty)
                        SizedBox(
                          height: 44,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              for (final g in _genres)
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: InputChip(
                                    label: Text(g),
                                    onDeleted: () =>
                                        setState(() => _genres.remove(g)),
                                  ),
                                ),
                              TextButton(
                                onPressed: () =>
                                    setState(() => _genres.clear()),
                                child: const Text('Limpar'),
                              ),
                            ],
                          ),
                        ),
                      if (!_isTieIn)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Gênero principal: Principal · Conexão: $kMainEdition',
                            style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant),
                          ),
                        ),

                      // Conexão (só para tie-ins)
                      if (_isTieIn) ...[
                        const SizedBox(height: 12),
                        _SuggestField(
                          controller: _connection,
                          label: 'Conexão (série/saga principal)*',
                          options: widget.lib.mainSeriesNames,
                          validator: _required,
                        ),
                      ],
                      const SizedBox(height: 12),

                      TextFormField(
                        controller: _publisher,
                        decoration: const InputDecoration(
                            labelText: 'Editora',
                            border: OutlineInputBorder()),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _busy ? null : _save,
                  child: const Text('Salvar'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Campo de texto livre que sugere valores já existentes (séries cadastradas).
class _SuggestField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final List<String> options;
  final String? Function(String?)? validator;

  const _SuggestField({
    required this.controller,
    required this.label,
    required this.options,
    this.validator,
  });

  @override
  State<_SuggestField> createState() => _SuggestFieldState();
}

class _SuggestFieldState extends State<_SuggestField> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RawAutocomplete<String>(
      textEditingController: widget.controller,
      focusNode: _focus,
      optionsBuilder: (value) {
        final q = value.text.trim().toLowerCase();
        return widget.options.where((o) => o.toLowerCase().contains(q));
      },
      onSelected: (s) => widget.controller.text = s,
      fieldViewBuilder: (context, controller, focusNode, onSubmit) {
        return TextFormField(
          controller: controller,
          focusNode: focusNode,
          decoration: InputDecoration(
              labelText: widget.label, border: const OutlineInputBorder()),
          validator: widget.validator,
        );
      },
      optionsViewBuilder: (context, onSelected, options) {
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4,
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 200, maxWidth: 400),
              child: ListView(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                children: [
                  for (final o in options)
                    ListTile(
                      dense: true,
                      title: Text(o),
                      onTap: () => onSelected(o),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
