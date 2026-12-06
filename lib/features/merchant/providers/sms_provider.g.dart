// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sms_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$smsNotifierHash() => r'be9222960b384861056d4cbd0dbbedeb765f1ba3';

/// Campagnes du commerce (`/merchant/campaigns`).
///
/// Cache-First + `@Riverpod(keepAlive: true)` : affiche immédiatement les données
/// en cache (évite 15-30 s d'attente réseau) et rafraîchit en arrière-plan,
/// avec pagination serveur (`loadMore`).
///
/// Copied from [SmsNotifier].
@ProviderFor(SmsNotifier)
final smsNotifierProvider =
    AsyncNotifierProvider<SmsNotifier, List<CampaignModel>>.internal(
  SmsNotifier.new,
  name: r'smsNotifierProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$smsNotifierHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$SmsNotifier = AsyncNotifier<List<CampaignModel>>;
String _$archivedCampaignsHash() => r'978dadfc6596137448a1fb5c85e8386a70202fa7';

/// See also [ArchivedCampaigns].
@ProviderFor(ArchivedCampaigns)
final archivedCampaignsProvider =
    AsyncNotifierProvider<ArchivedCampaigns, List<CampaignModel>>.internal(
  ArchivedCampaigns.new,
  name: r'archivedCampaignsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$archivedCampaignsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$ArchivedCampaigns = AsyncNotifier<List<CampaignModel>>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
