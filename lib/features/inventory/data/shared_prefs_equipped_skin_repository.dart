import 'package:shared_preferences/shared_preferences.dart';

import '../domain/skins.dart';

class SharedPrefsEquippedSkinRepository implements EquippedSkinRepository {
  SharedPrefsEquippedSkinRepository(this._prefs);

  final SharedPreferences _prefs;

  static const key = 'inventory.equippedSkin';

  @override
  String load() {
    final value = _prefs.get(key);
    return value is String && Skins.byId(value) != null ? value : Skins.neon.id;
  }

  @override
  Future<void> save(String skinId) => _prefs.setString(key, skinId);
}
