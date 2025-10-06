import 'package:go_router/go_router.dart';
import 'package:maru_interfaz/presentation/screens/cursos_screen.dart';
import 'package:maru_interfaz/presentation/screens/editor_screen.dart';

final GoRouter appRouter = GoRouter(
  routes: [
    GoRoute(
      path: '/',
      name: 'cursos',
      builder: (_, __) => const CursosScreen(),
    ),
    GoRoute(
      path: '/editor/new',
      name: 'editor-new',
      builder: (_, __) => const EditorScreen(productId: null),
    ),
    GoRoute(
  path: '/editor/:productId',
  name: 'editor',
  redirect: (ctx, state) {
    final id = state.pathParameters['productId']!;
    final ok = RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(id);
    return ok ? null : '/'; // bloquea /editor/31764
  },
  builder: (_, state) => EditorScreen(productId: state.pathParameters['productId']),
),

  ],
);
