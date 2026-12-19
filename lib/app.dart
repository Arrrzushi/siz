import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'data/flat_repository.dart';
import 'data/sample_flat.dart';
import 'platform/haptics.dart';
import 'platform/motion.dart';
import 'screens/home_shell.dart';
import 'screens/setup_screen.dart';
import 'state/flat_store.dart';
import 'theme/look.dart';
import 'widgets/big_cat.dart';
import 'widgets/controls.dart';

class SizApp extends StatelessWidget {
  const SizApp({super.key, required this.store});
  final FlatStore store;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
    value: store,
    child: const _App(),
  );
}

class _App extends StatelessWidget {
  const _App();

  @override
  Widget build(BuildContext context) {
    final enamel = context.select<FlatStore, Enamel>(
      (s) => s.hasFlat ? Enamel.of(s.flat.enamel) : Enamel.pistachio,
    );
    return MaterialApp(
      title: 'SIZ',
      debugShowCheckedModeBanner: false,
      theme: sizTheme(enamel),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            disableAnimations:
                media.disableAnimations || browserPrefersReducedMotion(),
          ),
          child: Listener(
            onPointerDown: (_) => Haptics.touched = true,
            child: child,
          ),
        );
      },
      // There is one way in, whatever the address says.
      onGenerateInitialRoutes: (_) => [_door()],
      onGenerateRoute: (_) => _door(),
    );
  }
}

Route<void> _door() => MaterialPageRoute(builder: (_) => const _Gate());

/// Picks the first screen from what the repository says.
class _Gate extends StatelessWidget {
  const _Gate();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<FlatStore>();
    return switch (store.state) {
      FridgeLoading() => const _Message(title: 'Opening the kitchen'),
      FridgeEmpty() => SetupScreen(store: store),
      FridgeReady() => HomeShell(store: store),
      FridgeFailed(:final message) => _Message(
        title: 'The fridge did not open',
        body: message,
        store: store,
      ),
    };
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.title, this.body, this.store});
  final String title;
  final String? body;
  final FlatStore? store;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Column(
            children: [
              const BigCatMagnet(size: 150),
              const SizedBox(height: 14),
              Text(title, textAlign: TextAlign.center, style: Type.heading),
              if (body != null) ...[
                const SizedBox(height: 8),
                Text(body!, textAlign: TextAlign.center, style: Type.body),
                const SizedBox(height: 18),
                PressButton(
                  label: 'Start a new fridge',
                  onTap: () => store!.leave(),
                ),
                LinkButton(
                  label: 'Look round a sample flat',
                  onTap: () => store!.openSample(
                    sampleFlat(store!.now),
                    me: sampleMe, prints: samplePrints()),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}
