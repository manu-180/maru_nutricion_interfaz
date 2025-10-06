import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:maru_interfaz/presentation/screens/editor/tabs/curriculum_tab.dart';
import 'package:maru_interfaz/presentation/screens/editor/tabs/datos_tab.dart';

class EditorScreen extends StatefulWidget {
  final String? productId;
  const EditorScreen({super.key, required this.productId});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this);

  @override
  void dispose() { _tabs.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.productId == null;
    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onTap: () => context.push("/"),
          child: Text(isNew ? 'Nuevo curso' : 'Editor')),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Datos'),
            Tab(text: 'Currículum'),
            Tab(text: 'Medios'),
            Tab(text: 'Publicar'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          DatosTab(productId: widget.productId),
          CurriculumTab(productId: widget.productId),
          const Center(child: Text('Medios')),
          const Center(child: Text('Publicar')),
        ],
      ),
    );
  }
}
