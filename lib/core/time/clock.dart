import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Current time source. Override in tests for a deterministic "now" (daily
/// rewards, missions and sync timestamps all read it).
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
