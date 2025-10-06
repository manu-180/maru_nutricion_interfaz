// lib/presentation/screens/editor/tabs/datos_tab.dart
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';

class DatosTab extends StatefulWidget {
  final String? productId; // null => nuevo
  const DatosTab({super.key, required this.productId});

  @override
  State<DatosTab> createState() => _DatosTabState();
}

class _DatosTabState extends State<DatosTab> {
  final _form = GlobalKey<FormState>();

  // controllers
  final _title = TextEditingController();
  final _slug = TextEditingController();
  final _description = TextEditingController();
  final _coverUrl = TextEditingController();
  final _price = TextEditingController();      // $ 2999.00
  final _accessDays = TextEditingController(); // días

  String _kind = 'curso'; // 'curso' | 'plan'
  bool _includesWhatsapp = false;
  bool _loading = true;
  bool _saving = false;
  bool _uploading = false;
  bool _slugEditedByUser = false;

  @override
  void initState() {
    super.initState();
    _title.addListener(() {
      if (!_slugEditedByUser) _slug.text = _slugify(_title.text);
    });
    _loadIfEditing();
  }

  @override
  void dispose() {
    _title.dispose();
    _slug.dispose();
    _description.dispose();
    _coverUrl.dispose();
    _price.dispose();
    _accessDays.dispose();
    super.dispose();
  }

  /* ------------------------------- DATA LOAD ------------------------------ */

  Future<void> _loadIfEditing() async {
    if (widget.productId == null) {
      setState(() => _loading = false);
      return;
    }
    final sb = Supabase.instance.client;
    final pid = widget.productId!;
    final row = await sb
        .from('maru_products')
        .select(
            'title, slug, kind, description, cover_url, price_cents, includes_whatsapp, access_days')
        .eq('id', pid)
        .maybeSingle();

    if (row != null) {
      _title.text = (row['title'] as String?) ?? '';
      _slug.text = (row['slug'] as String?) ?? '';
      _kind = (row['kind'] as String?) ?? 'curso';
      _description.text = (row['description'] as String?) ?? '';
      _coverUrl.text = (row['cover_url'] as String?) ?? '';
      _price.text =
          (((row['price_cents'] as num?)?.toInt() ?? 0) / 100).toStringAsFixed(2);
      _includesWhatsapp = (row['includes_whatsapp'] as bool?) ?? false;
      _accessDays.text = (row['access_days'] as int?)?.toString() ?? '';
    }
    setState(() => _loading = false);
  }

  /* --------------------------------- HELPERS ------------------------------ */

  String _slugify(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9\s-]'), '')
      .replaceAll(RegExp(r'\s+'), '-')
      .replaceAll(RegExp(r'-+'), '-')
      .trim();

  int _priceToCents(String input) {
    final v = double.tryParse(input.replaceAll(',', '.')) ?? 0;
    return (v * 100).round();
  }

  /* ------------------------------ FILE UPLOAD ----------------------------- */

  Future<void> _pickAndUploadCover() async {
    try {
      setState(() => _uploading = true);

      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: false,
        withData: false,
      );
      if (result == null || result.files.single.path == null) {
        setState(() => _uploading = false);
        return; // cancelado
      }

      final file = File(result.files.single.path!);
      final ext = p.extension(file.path); // ".png" | ".jpg" | ...
      final ts = DateTime.now().millisecondsSinceEpoch;
      final safeSlug = (_slug.text.isEmpty ? 'cover' : _slug.text);
      final pathInBucket = 'covers/$safeSlug-$ts$ext';

      final sb = Supabase.instance.client;
      // Subir (bucket público: maru_nutricion)
      await sb.storage.from('maru_nutricion').upload(
            pathInBucket,
            file,
            fileOptions: const FileOptions(
              cacheControl: '3600',
              upsert: true,
            ),
          );

      // Obtener URL pública
      final publicUrl =
          sb.storage.from('maru_nutricion').getPublicUrl(pathInBucket);

      setState(() {
        _coverUrl.text = publicUrl;
        _uploading = false;
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Imagen subida ✔')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _uploading = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Error al subir: $e')));
    }
  }

  /* ---------------------------------- SAVE -------------------------------- */

Future<void> _save() async {
  if (!_form.currentState!.validate()) return;
  setState(() => _saving = true);

  bool isUuid(String s) => RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(s);
  final sb = Supabase.instance.client;

  final payload = {
    'title': _title.text.trim(),
    'slug': _slugify(_title.text.trim()),
    'kind': _kind,
    'description': _description.text.trim(),
    'cover_url': _coverUrl.text.trim(),
    'price_cents': _priceToCents(_price.text),
    'includes_whatsapp': _kind == 'plan' ? _includesWhatsapp : false,
    'access_days': _accessDays.text.trim().isEmpty
        ? null
        : int.tryParse(_accessDays.text.trim()),
  };

  try {
    final pid = widget.productId;

    // CREATE
    if (pid == null) {
      final inserted = await sb
          .from('maru_products')
          .insert(payload)
          .select('id')
          .single(); // fuerza RETURNING
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Curso creado')));
      context.go('/editor/${inserted['id']}');
      return;
    }

    // UPDATE — verificación por lista (evita 406 cuando 0 filas)
    if (!isUuid(pid)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('ID inválido: $pid')));
      return;
    }

    try {
      final rows = await sb
          .from('maru_products')
          .update(payload)
          .eq('id', pid)
          .select('id');   // representation; si RLS bloquea → lista vacía


      final list = (rows is List) ? rows : <dynamic>[];

      if (list.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se guardó (RLS o WHERE no matcheó).')),
        );
        return;
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Cambios guardados')));
    } on PostgrestException catch (e) {
      if (!mounted) return;
      // En algunos casos el servidor responde 406 con mensaje:
      // "JSON object requested, multiple (or no) rows returned"
      final msg = (e.message ?? '').toLowerCase();
      if (e.code == 'PGRST116' || msg.contains('multiple (or no) rows')) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se guardó (0 filas afectadas).')),
        );
      } else {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: ${e.message}')));
      }
      return;
    }
  } catch (e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Error: $e')));
  } finally {
    if (mounted) setState(() => _saving = false);
  }
}




  /* ---------------------------------- UI ---------------------------------- */

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final theme = Theme.of(context);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Row 1: Título + Slug + Tipo
                Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: TextFormField(
                        controller: _title,
                        decoration: const InputDecoration(labelText: 'Título *'),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                      ),
                    ),
                  
                  
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<String>(
                        value: _kind,
                        items: const [
                          DropdownMenuItem(value: 'curso', child: Text('curso')),
                          DropdownMenuItem(value: 'plan', child: Text('plan')),
                        ],
                        onChanged: (v) => setState(() {
                          _kind = v ?? 'curso';
                          if (_kind != 'plan') _includesWhatsapp = false;
                        }),
                        decoration: const InputDecoration(labelText: 'Tipo *'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Row 2: Cover + Precio + Acceso días
                Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _coverUrl,
                              decoration: const InputDecoration(
                                labelText: 'Cover URL',
                                hintText: 'https://… (o subí una imagen)',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            onPressed: _uploading ? null : _pickAndUploadCover,
                            icon: _uploading
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.upload),
                            label: Text(_uploading ? 'Subiendo…' : 'Subir'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: _price,
                        decoration: const InputDecoration(labelText: 'Precio *'),
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        validator: (v) =>
                            (_priceToCents(v ?? '') <= 0) ? 'Inválido' : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: _accessDays,
                        decoration: const InputDecoration(
                            labelText: 'Días de acceso (opcional)'),
                        keyboardType:
                            const TextInputType.numberWithOptions(signed: false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Preview cover
                if (_coverUrl.text.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8.0, bottom: 4),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(
                        _coverUrl.text,
                        height: 140,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          height: 140,
                          color: theme.colorScheme.secondaryContainer
                              .withOpacity(.35),
                          alignment: Alignment.center,
                          child: const Text('No se pudo previsualizar'),
                        ),
                      ),
                    ),
                  ),

                // Solo para planes
                if (_kind == 'plan') ...[
                  const SizedBox(height: 8),
                  SwitchListTile(
                    value: _includesWhatsapp,
                    onChanged: (v) => setState(() => _includesWhatsapp = v),
                    title: const Text('Incluye WhatsApp'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ],

                const SizedBox(height: 8),
                TextFormField(
                  controller: _description,
                  minLines: 4,
                  maxLines: 8,
                  decoration: const InputDecoration(labelText: 'Descripción'),
                ),
                const SizedBox(height: 20),

                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save),
                    label: Text(_saving ? 'Guardando…' : 'Guardar'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
