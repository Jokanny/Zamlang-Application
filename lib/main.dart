import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';

import 'api.dart';
import 'config.dart';
import 'screens/auth_screen.dart';
import 'screens/home_screen.dart';
import 'state.dart';
import 'theme.dart';
import 'widgets/common.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState(ApiClient(baseUrl: apiBaseUrl()))..restore();
  runApp(ZamlangApp(state: state));
}


class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();
}

class ZamlangApp extends StatelessWidget {
  const ZamlangApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Zamlang',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      scrollBehavior: const AppScrollBehavior(),
      home: ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          if (!state.ready) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }
          if (state.startupError != null) {
            return Scaffold(body: LoadError(message: state.startupError!, onRetry: state.restore));
          }
          // Keyed by user so logging out and in again starts with fresh screens.
          return state.loggedIn
              ? HomeScreen(key: ValueKey(state.user!.id), state: state)
              : AuthScreen(state: state);
        },
      ),
    );
  }
}
