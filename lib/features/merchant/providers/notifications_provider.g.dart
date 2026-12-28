// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'notifications_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$merchantNotificationsNotifierHash() =>
    r'eddc512d2576824c6f51ec55a0c7d55bcfca46c0';

/// Centre de notifications marchand (`/merchant/notifications`).
///
/// Cache-First + `@Riverpod(keepAlive: true)` : affiche immédiatement le cache
/// local et rafraîchit en arrière-plan pour éviter toute attente bloquante.
///
/// Copied from [MerchantNotificationsNotifier].
@ProviderFor(MerchantNotificationsNotifier)
final merchantNotificationsNotifierProvider = AsyncNotifierProvider<
    MerchantNotificationsNotifier, List<AppNotification>>.internal(
  MerchantNotificationsNotifier.new,
  name: r'merchantNotificationsNotifierProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$merchantNotificationsNotifierHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$MerchantNotificationsNotifier = AsyncNotifier<List<AppNotification>>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
