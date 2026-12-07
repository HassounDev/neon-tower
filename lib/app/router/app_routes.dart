/// Route paths. Navigate with `context.go(AppRoutes.x)`; never hardcode paths
/// in widgets. Every screen is a child of home, so Back always returns there.
abstract final class AppRoutes {
  static const home = '/';
  static const playInfinity = '/play/infinity';
  static const levels = '/levels';

  /// `/levels/<id>`: plays one level (Back returns to the map).
  static String level(String id) => '/levels/$id';
  static const shop = '/shop';
  static const missions = '/missions';
  static const inventory = '/inventory';
  static const profile = '/profile';
  static const settings = '/settings';
  static const account = '/settings/account';

  /// Development builds only.
  static const adsDiagnostics = '/settings/ads';
  static const wallet = '/wallet';
}
