import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CursosScreen extends StatelessWidget {
  const CursosScreen({super.key});

  static const double _maxWidth = 1100;

  // ✅ helper simple para validar UUID
  bool _isUuid(String s) => RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(s);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cursos'),
        actions: [
          FilledButton.icon(
            onPressed: () => context.go('/editor/new'), // ✅ antes: TODO
            icon: const Icon(Icons.add),
            label: const Text('Nuevo curso'),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxWidth),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: FutureBuilder<List<_MaruProduct>>(
              future: _fetchProducts(),
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return Center(
                    child: Text('Error: ${snap.error}', style: theme.textTheme.bodyLarge),
                  );
                }
                final items = snap.data ?? const <_MaruProduct>[];
                if (items.isEmpty) return const _EmptyState();

                return Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: DataTable(
                      columns: const [
                        DataColumn(label: Text('Título')),
                        DataColumn(label: Text('Tipo')),
                        DataColumn(label: Text('Precio')),
                        DataColumn(label: Text('Publicado')),
                      ],
                      rows: items.map((p) {
                        return DataRow(
                          cells: [
                            DataCell(Text(p.title)),
                            DataCell(Text(p.kind)),
                            DataCell(Text(_fmtPrice(p.priceCents))),
                            DataCell(
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Chip(
                                  label: Text(p.isPublished ? 'Sí' : 'No'),
                                  backgroundColor: p.isPublished
                                      ? Theme.of(context).colorScheme.primary.withOpacity(.15)
                                      : Colors.black12,
                                  labelStyle: TextStyle(
                                    color: p.isPublished
                                        ? Theme.of(context).colorScheme.primary
                                        : Colors.black54,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          onSelectChanged: (_) {
                            // ✅ usar go y validar UUID
                            final id = p.id;
                            if (_isUuid(id)) {
                              context.go('/editor/$id');
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('ID inválido: $id')),
                              );
                            }
                          },
                        );
                      }).toList(),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/* ------------------------- helpers / modelo simple ------------------------ */

String _fmtPrice(int cents) {
  final v = (cents / 100).toStringAsFixed(2);
  return '\$$v';
}

class _MaruProduct {
  final String id;
  final String title;
  final String slug;
  final String kind;
  final int priceCents;
  final bool isPublished;

  _MaruProduct({
    required this.id,
    required this.title,
    required this.slug,
    required this.kind,
    required this.priceCents,
    required this.isPublished,
  });

  factory _MaruProduct.fromMap(Map<String, dynamic> m) => _MaruProduct(
        id: m['id'] as String,
        title: m['title'] as String? ?? '',
        slug: m['slug'] as String? ?? '',
        kind: m['kind'] as String? ?? '',
        priceCents: (m['price_cents'] as num?)?.toInt() ?? 0,
        isPublished: (m['is_published'] as bool?) ?? false,
      );
}

Future<List<_MaruProduct>> _fetchProducts() async {
  final sb = Supabase.instance.client;
  final data = await sb
      .from('maru_products')
      .select('id, title, slug, kind, price_cents, is_published')
      .order('created_at', ascending: false);
  return (data as List)
      .map((e) => _MaruProduct.fromMap(e as Map<String, dynamic>))
      .toList();
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: 220,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer.withOpacity(.25),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Text('No hay cursos aún. Creá el primero con “Nuevo curso”.'),
    );
  }
}
