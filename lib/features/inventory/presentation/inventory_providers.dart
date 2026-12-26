import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../infrastructure/storage/shared_preferences_provider.dart';
import '../../../shared/theme/neon_colors.dart';
import '../../wallet/presentation/wallet_providers.dart';
import '../data/shared_prefs_equipped_skin_repository.dart';
import '../domain/skins.dart';

final equippedSkinRepositoryProvider = Provider<EquippedSkinRepository>(
  (ref) =>
      SharedPrefsEquippedSkinRepository(ref.watch(sharedPreferencesProvider)),
);

final equippedSkinProvider = NotifierProvider<EquippedSkinController, String>(
  EquippedSkinController.new,
);

class EquippedSkinController extends Notifier<String> {
  @override
  String build() {
    final saved = ref.watch(equippedSkinRepositoryProvider).load();
    // A skin that is no longer owned (e.g. reversed purchase) falls back to
    // the default.
    final owned = ref.watch(ownedItemsProvider).value;
    final skin = Skins.byId(saved);
    if (skin == null || (owned != null && !Skins.isOwned(skin, owned))) {
      return Skins.neon.id;
    }
    return saved;
  }

  /// Back to a new player's skin (account deletion).
  Future<void> reset() => equip(Skins.neon.id);

  /// Takes over the account's skin (shown only when owned, see [build]).
  Future<void> adopt(String skinId) async {
    await ref.read(equippedSkinRepositoryProvider).save(skinId);
    if (ref.mounted) ref.invalidateSelf();
  }

  Future<void> equip(String skinId) async {
    state = skinId;
    await ref.read(equippedSkinRepositoryProvider).save(skinId);
  }
}

/// Block colours of each skin.
const skinPalettes = <String, List<Color>>{
  'skin.sunset': [Color(0xFFFF6B35), Color(0xFFFF2BD6), Color(0xFFFFD84D)],
  'skin.ice': [Color(0xFFBDF4FF), Color(0xFF5CC8FF), Color(0xFFE6E6FF)],
  'skin.toxic': [Color(0xFFB6FF3B), Color(0xFF39FF88), Color(0xFFEFFF5C)],
  'skin.gold': [Color(0xFFFFD84D), Color(0xFFFFB000), Color(0xFFFFF1A8)],
  'skin.prism': [
    Color(0xFFFF3B3B),
    Color(0xFFFFA63B),
    Color(0xFFFFF33B),
    Color(0xFF3BFF6E),
    Color(0xFF3BC9FF),
    Color(0xFF8A5CFF),
  ],
  'skin.aurora': [
    Color(0xFF4DFFC3),
    Color(0xFF3BC9FF),
    Color(0xFF8A5CFF),
    Color(0xFFFF2BD6),
  ],
  'skin.void': [
    Color(0xFF8A5CFF),
    Color(0xFF2B1A66),
    Color(0xFFF4F2FF),
    Color(0xFF5B2BFF),
  ],
};

/// Palette to draw with: the equipped skin, or [fallback] for the default
/// skin (each world / mode keeps its own neon colours).
List<Color> paletteFor(String skinId, List<Color> fallback) =>
    skinPalettes[skinId] ?? fallback;

/// Default skin preview colours.
const neonPreview = NeonColors.blockCycle;
