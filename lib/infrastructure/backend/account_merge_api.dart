import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../firebase/firebase_initializer.dart';
import 'functions_backend_api.dart';

/// What the server answered to a merge.
enum MergeOutcome {
  merged,

  /// Never possible with this ticket (expired, already used).
  rejected,

  /// Not confirmed (offline, server error): keep the ticket, try again.
  unavailable,
}

/// Merges a guest into the player's Apple account on the server
/// (functions/src/account_merge.ts).
abstract interface class AccountMergeApi {
  /// The ticket of the signed-in guest; null when it cannot be had now.
  /// Never throws.
  Future<String?> prepareMerge();

  /// Moves the ticket's guest into the signed-in Apple account. Safe to
  /// repeat. Never throws.
  Future<MergeOutcome> completeMerge(String ticket);
}

class FunctionsAccountMergeApi implements AccountMergeApi {
  FunctionsAccountMergeApi({CallFunction? call})
    : _call = call ?? _firebaseCall;

  static const timeout = Duration(seconds: 60);

  final CallFunction _call;

  static Future<Object?> _firebaseCall(
    String name,
    Map<String, Object?> data,
  ) async {
    final callable = FirebaseFunctions.instanceFor(
      region: FunctionsBackendApi.region,
    ).httpsCallable(name, options: HttpsCallableOptions(timeout: timeout));
    return (await callable.call<Object?>(data)).data;
  }

  @override
  Future<String?> prepareMerge() async {
    try {
      final data = await _call('prepareMerge', const {});
      final ticket = data is Map ? data['ticket'] : null;
      return ticket is String && ticket.isNotEmpty ? ticket : null;
    } on Object {
      return null;
    }
  }

  @override
  Future<MergeOutcome> completeMerge(String ticket) async {
    try {
      final data = await _call('completeMerge', {'ticket': ticket});
      return switch (data is Map ? data['status'] : null) {
        'merged' => MergeOutcome.merged,
        'rejected' => MergeOutcome.rejected,
        _ => MergeOutcome.unavailable,
      };
    } on Object {
      return MergeOutcome.unavailable;
    }
  }
}

class NoAccountMergeApi implements AccountMergeApi {
  const NoAccountMergeApi();

  @override
  Future<String?> prepareMerge() async => null;

  @override
  Future<MergeOutcome> completeMerge(String ticket) async =>
      MergeOutcome.unavailable;
}

final accountMergeApiProvider = Provider<AccountMergeApi>(
  (ref) => ref.watch(firebaseAvailableProvider)
      ? FunctionsAccountMergeApi()
      : const NoAccountMergeApi(),
);
