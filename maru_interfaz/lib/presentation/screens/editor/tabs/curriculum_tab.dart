import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:convert' show base64, utf8;
import 'dart:math' as math;

const _tusChunkSize = 4 * 1024 * 1024;
const String _ADMIN_TOKEN = 'p_1c2QkzV4-8pK3m9S6TaYwZfJx7rUd0';


class CurriculumTab extends StatefulWidget {
  final String? productId; // requiere un curso creado
  const CurriculumTab({super.key, required this.productId});

  @override
  State<CurriculumTab> createState() => _CurriculumTabState();
}

class _CurriculumTabState extends State<CurriculumTab> {
  late Future<List<_Lesson>> _future;
  bool _uploadingVideo = false; // estado para subir a Cloudflare

  @override
  void initState() {
    super.initState();
    _future = _fetchLessons();
  }

  Future<List<_Lesson>> _fetchLessons() async {
    if (widget.productId == null) return [];
    final pid = widget.productId!;
    final sb = Supabase.instance.client;
    final data = await sb
        .from('maru_lessons')
        .select(
            'id, product_id, title, section, position, duration_sec, provider, playback_id, thumbnail_url, free_preview')
        .eq('product_id', pid)
        .order('section', ascending: true)
        .order('position', ascending: true);
    return (data as List)
        .map((e) => _Lesson.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  void _refresh() {
    setState(() {
      _future = _fetchLessons();
    });
  }

  // ---------------------- Cloudflare: pedir URL y subir ----------------------

 

Future<_CFDirectUpload> _requestDirectUploadUrl() async {
  final sb = Supabase.instance.client;
  final res = await sb.functions.invoke('cf_direct_upload', body: {});
  final map = (res.data ?? {}) as Map<String, dynamic>;

  if (map['ok'] != true) {
    final cf = map['cloudflare'];
    String msg = 'No se pudo crear la URL de subida.';
    if (cf is Map) {
      final errors = (cf['errors'] as List?) ?? const [];
      final messages = (cf['messages'] as List?) ?? const [];
      if (errors.isNotEmpty) {
        final e = errors.first as Map;
        msg = '[${e['code']}] ${e['message']}';
      } else if (messages.isNotEmpty) {
        final m = messages.first as Map;
        msg = '[${m['code']}] ${m['message']}';
      }
    } else if (map['error'] != null) {
      msg = map['error'].toString();
    }
    throw msg;
  }

  final uploadUrl = map['uploadURL'] as String?;
  final uid = map['uid'] as String?;
  if (uploadUrl == null || uid == null) {
    throw 'Respuesta inválida de la función.';
  }
  return _CFDirectUpload(Uri.parse(uploadUrl), uid);
}



 Future<void> _tusUploadBytes({
  required Uri endpoint,           // cfg.url (uploadURL)
  required Uint8List bytes,        // contenido del archivo
  required String fileName,        // nombre del archivo
}) async {
  final client = http.Client();
  try {
    // 1) Crear el recurso TUS (POST)
    final createRes = await client.post(
      endpoint,
      headers: {
        'Tus-Resumable': '1.0.0',
        'Upload-Length': bytes.length.toString(),
        'Upload-Metadata':
            'name ${base64.encode(utf8.encode(fileName))}', // opcional pero útil
      },
    );
    if (createRes.statusCode != 201) {
      throw 'TUS create ${createRes.statusCode}: ${createRes.body}';
    }

    // Cloudflare devuelve la URL final en Location
    final location = createRes.headers['location'] ?? createRes.headers['Location'];
    if (location == null || location.isEmpty) {
      throw 'TUS: faltó Location en la respuesta de creación.';
    }
    final uploadUrl = Uri.parse(location);

    // 2) Enviar el archivo por PATCH en chunks
    int offset = 0;
    while (offset < bytes.length) {
      final end = math.min(offset + _tusChunkSize, bytes.length);
      final chunk = bytes.sublist(offset, end);

      final req = http.Request('PATCH', uploadUrl)
        ..headers.addAll({
          'Tus-Resumable': '1.0.0',
          'Upload-Offset': offset.toString(),
          'Content-Type': 'application/offset+octet-stream',
        })
        ..bodyBytes = chunk;

      final res = await client.send(req);
      final resBody = await res.stream.bytesToString();
      if (res.statusCode != 204) {
        throw 'TUS patch ${res.statusCode}: $resBody';
      }

      // El nuevo offset viene en el header 'Upload-Offset'
      final next = int.tryParse(res.headers['upload-offset'] ?? '');
      offset = next ?? end;
    }
  } finally {
    client.close();
  }
}

// Versión TUS leyendo desde archivo (móvil/escritorio) para no cargar todo en RAM
Future<void> _tusUploadFile({
  required Uri endpoint,
  required File file,
  required String fileName,
}) async {
  final client = http.Client();
  try {
    final length = await file.length();

    // 1) Crear el recurso
    final createRes = await client.post(
      endpoint,
      headers: {
        'Tus-Resumable': '1.0.0',
        'Upload-Length': length.toString(),
        'Upload-Metadata': 'name ${base64.encode(utf8.encode(fileName))}',
      },
    );
    if (createRes.statusCode != 201) {
      throw 'TUS create ${createRes.statusCode}: ${createRes.body}';
    }
    final location = createRes.headers['location'] ?? createRes.headers['Location'];
    if (location == null || location.isEmpty) {
      throw 'TUS: faltó Location en la respuesta de creación.';
    }
    final uploadUrl = Uri.parse(location);

    // 2) Leer en chunks y hacer PATCH
    int offset = 0;
    final raf = await file.open();
    try {
      while (offset < length) {
        final size = math.min(_tusChunkSize, length - offset);
        final chunk = await raf.read(size);

        final req = http.Request('PATCH', uploadUrl)
          ..headers.addAll({
            'Tus-Resumable': '1.0.0',
            'Upload-Offset': offset.toString(),
            'Content-Type': 'application/offset+octet-stream',
          })
          ..bodyBytes = chunk;

        final res = await client.send(req);
        final resBody = await res.stream.bytesToString();
        if (res.statusCode != 204) {
          throw 'TUS patch ${res.statusCode}: $resBody';
        }
        final next = int.tryParse(res.headers['upload-offset'] ?? '');
        offset = next ?? (offset + size);
      }
    } finally {
      await raf.close();
    }
  } finally {
    client.close();
  }
}

// -----------------------------------------------------------------
// Reemplaza tu _pickAndUploadToCloudflare por esta versión TUS
// -----------------------------------------------------------------
Future<void> _pickAndUploadToCloudflare(
  TextEditingController playbackIdCtrl, {
  void Function()? setStateDialog,
}) async {
  if (_uploadingVideo) return;

  final picked = await FilePicker.platform.pickFiles(
    type: FileType.video,
    allowMultiple: false,
    withData: kIsWeb, // en Web necesitamos bytes
  );
  if (picked == null) return;

  setState(() => _uploadingVideo = true);
  setStateDialog?.call();

  try {
    // 1) Pedir URL firmada (tu función ya devuelve ok, uploadURL y uid)
    final cfg = await _requestDirectUploadUrl();

    // 2) Subir por multipart/form-data con campo 'file'
    final req = http.MultipartRequest('POST', cfg.url);

    if (kIsWeb) {
      final pf = picked.files.single;
      final bytes = pf.bytes;
      if (bytes == null) throw 'No se pudieron leer los bytes del archivo.';
      // NO forzar contentType; que http lo arme con boundary
      req.files.add(http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: pf.name,
      ));
    } else {
      final path = picked.files.single.path;
      if (path == null) throw 'Path vacío.';
      req.files.add(await http.MultipartFile.fromPath(
        'file',
        path,
        filename: p.basename(path),
      ));
    }

    final res = await req.send();
    final body = await res.stream.bytesToString();

    // Cloudflare acepta 200 o 201 según cuenta/infra
    if (res.statusCode != 200 && res.statusCode != 201) {
      throw 'Upload ${res.statusCode}: $body';
    }

    // 3) Éxito → el uid retornado por la función es tu playback_id
    playbackIdCtrl.text = cfg.uid;

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Video subido a Cloudflare ✔')),
    );
  } catch (e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Error subiendo video: $e')),
    );
  } finally {
    if (mounted) {
      setState(() => _uploadingVideo = false);
      setStateDialog?.call();
    }
  }
}

  // ---------------------------- Alta de lección ------------------------------

  
Future<void> _addLessonDialog({String? presetSection}) async {
  if (widget.productId == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Guardá los Datos primero para obtener un ID')),
    );
    return;
  }

  final form = GlobalKey<FormState>();
  final title = TextEditingController();
  final section = TextEditingController(text: presetSection ?? '');
  final duration = TextEditingController();
  final playbackId = TextEditingController();
  bool freePreview = false;

  final ok = await showDialog<bool>(
    context: context,
    builder: (_) => StatefulBuilder(
      builder: (context, setStateDialog) {
        return AlertDialog(
          title: const Text('Nueva lección'),
          content: Form(
            key: form,
            child: SizedBox(
              width: 520,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: section,
                    decoration: const InputDecoration(labelText: 'Módulo (section) *'),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                  ),
                  TextFormField(
                    controller: title,
                    decoration: const InputDecoration(labelText: 'Título *'),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                  ),
                  TextFormField(
                    controller: duration,
                    decoration:
                        const InputDecoration(labelText: 'Duración (segundos)'),
                    keyboardType:
                        const TextInputType.numberWithOptions(signed: false),
                  ),
                  const SizedBox(height: 8),

                  // --- Subida a Cloudflare (tu botón actual) ---
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: playbackId,
                          decoration: const InputDecoration(
                            labelText: 'Cloudflare playback_id',
                            hintText:
                                'Se autocompleta al subir el archivo (o pegalo manual).',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: _uploadingVideo
                            ? null
                            : () async {
                                await _pickAndUploadToCloudflare(
                                  playbackId,
                                  setStateDialog: () => setStateDialog(() {}),
                                );
                              },
                        icon: _uploadingVideo
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.cloud_upload),
                        label: Text(_uploadingVideo ? 'Subiendo…' : 'Subir'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  SwitchListTile(
                    value: freePreview,
                    onChanged: (v) => setStateDialog(() => freePreview = v),
                    title: const Text('Lección en vista previa (gratis)'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) {
                  Navigator.pop(context, true);
                }
              },
              child: const Text('Agregar'),
            ),
          ],
        );
      },
    ),
  );

  if (ok != true) return;

  // ---------- calcular siguiente position dentro de la section ----------
  final pid = widget.productId!;
  final sb = Supabase.instance.client;
  final last = await sb
      .from('maru_lessons')
      .select('position')
      .eq('product_id', pid)
      .eq('section', section.text.trim())
      .order('position', ascending: false)
      .limit(1)
      .maybeSingle();
  final nextPos = ((last?['position'] as int?) ?? 0) + 1;

  // ---------- construir payload para la Edge Function ----------
  final payload = {
    'product_id': pid,
    'title': title.text.trim(),
    'section': section.text.trim(),
    'position': nextPos,
    'duration_sec': int.tryParse(duration.text.trim()),
    'provider': 'cloudflare',
    'playback_id':
        playbackId.text.trim().isEmpty ? null : playbackId.text.trim(),
    'thumbnail_url': null,
    'free_preview': freePreview,
  };

  try {
    // 🔐 Insert seguro vía Service Role en la Edge Function
    final res = await sb.functions.invoke(
      'admin_insert_lesson',
      body: payload,
      headers: {
        'x-admin-token': _ADMIN_TOKEN, // debe matchear el Secret del Dashboard
      },
    );

    final map = (res.data ?? {}) as Map<String, dynamic>;
    if (map['ok'] != true) {
      // si la función devolvió error estructurado
      throw 'Insert falló: ${map['error'] ?? map}';
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Lección creada')),
    );
    _refresh();
  } catch (e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Error al crear la lección: $e')),
    );
  }
}
  Future<void> _togglePreview(_Lesson l, bool value) async {
    final sb = Supabase.instance.client;
    await sb.from('maru_lessons').update({'free_preview': value}).eq('id', l.id);
    _refresh();
  }

  Future<void> _deleteLesson(_Lesson l) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Eliminar lección'),
        content: Text('¿Seguro que querés eliminar "${l.title}"?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Eliminar')),
        ],
      ),
    );
    if (ok != true) return;

    final sb = Supabase.instance.client;
    try {
      final res = await sb
          .from('maru_lessons')
          .delete()
          .eq('id', l.id)
          .select('id'); // lista (evita 406)

      final deletedCount = (res as List).length;

      if (deletedCount == 0) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('No se eliminó (RLS o WHERE no matcheó).')),
        );
        return;
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lección eliminada ✔')),
      );
      _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al eliminar: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.productId == null) {
      return const Center(child: Text('Guardá el curso en “Datos” para continuar.'));
    }

    return FutureBuilder<List<_Lesson>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final lessons = snap.data ?? const <_Lesson>[];
        if (lessons.isEmpty) {
          return _EmptyCurriculum(onAddFirst: () => _addLessonDialog());
        }

        // agrupar por section
        final sections = <String, List<_Lesson>>{};
        for (final l in lessons) {
          sections.putIfAbsent(l.section, () => []).add(l);
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: () => _addLessonDialog(),
                icon: const Icon(Icons.add),
                label: const Text('Agregar lección / módulo'),
              ),
            ),
            const SizedBox(height: 8),
            ...sections.entries.map((e) {
              final section = e.key;
              final items = e.value;
              return Card(
                margin: const EdgeInsets.symmetric(vertical: 8),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(section,
                              style: Theme.of(context).textTheme.titleMedium),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: () =>
                                _addLessonDialog(presetSection: section),
                            icon: const Icon(Icons.add),
                            label: const Text('Agregar lección'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ...items.map((l) => ListTile(
                            title: Text(l.title),
                            subtitle: Text(
                                'Posición ${l.position} · ${l.durationSec ?? 0}s'),
                            leading: const Icon(Icons.play_circle_outline),
                            trailing: Wrap(
                              spacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text('Preview'),
                                    Switch(
                                      value: l.freePreview,
                                      onChanged: (v) => _togglePreview(l, v),
                                    ),
                                  ],
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () => _deleteLesson(l),
                                  tooltip: 'Eliminar',
                                ),
                              ],
                            ),
                          )),
                    ],
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }
}

/* ------------------------------ modelos simples --------------------------- */

class _Lesson {
  final String id;
  final String productId;
  final String title;
  final String section;
  final int position;
  final int? durationSec;
  final String? provider;
  final String? playbackId;
  final String? thumbnailUrl;
  final bool freePreview;

  _Lesson({
    required this.id,
    required this.productId,
    required this.title,
    required this.section,
    required this.position,
    required this.durationSec,
    required this.provider,
    required this.playbackId,
    required this.thumbnailUrl,
    required this.freePreview,
  });

  factory _Lesson.fromMap(Map<String, dynamic> m) => _Lesson(
        id: m['id'] as String,
        productId: m['product_id'] as String,
        title: m['title'] as String? ?? '',
        section: m['section'] as String? ?? '',
        position: (m['position'] as num?)?.toInt() ?? 0,
        durationSec: (m['duration_sec'] as num?)?.toInt(),
        provider: m['provider'] as String?,
        playbackId: m['playback_id'] as String?,
        thumbnailUrl: m['thumbnail_url'] as String?,
        freePreview: (m['free_preview'] as bool?) ?? false,
      );
}

/* ------------------------------- vacio estado ----------------------------- */

class _EmptyCurriculum extends StatelessWidget {
  final VoidCallback onAddFirst;
  const _EmptyCurriculum({required this.onAddFirst});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Container(
        height: 220,
        margin: const EdgeInsets.all(24),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: theme.colorScheme.secondaryContainer.withOpacity(.25),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Aún no hay lecciones'),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: onAddFirst,
              icon: const Icon(Icons.add),
              label: const Text('Agregar la primera lección'),
            ),
          ],
        ),
      ),
    );
  }
}
 class _CFDirectUpload {
  final Uri url;
  final String uid;
  _CFDirectUpload(this.url, this.uid);
}