import 'package:web/web.dart' as web;

/// Flutter web does not pass this setting on, so ask the browser.
bool browserPrefersReducedMotion() =>
    web.window.matchMedia('(prefers-reduced-motion: reduce)').matches;
