// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'dashboard_stats_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$dashboardStatsNotifierHash() =>
    r'b42fb93e0d0f321e59f1724983eb1ef4f9f607d9';

/// Statistiques du dashboard marchand (`GET /merchant/stats`) : clientèle,
/// tampons du jour, récompenses en attente et dernières validations.
///
/// Approche Cache-First + KeepAlive : affiche instantanément le cache local
/// puis rafraîchit silencieusement en arrière-plan.
///
/// Copied from [DashboardStatsNotifier].
@ProviderFor(DashboardStatsNotifier)
final dashboardStatsNotifierProvider =
    AsyncNotifierProvider<DashboardStatsNotifier, DashboardStats>.internal(
  DashboardStatsNotifier.new,
  name: r'dashboardStatsNotifierProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$dashboardStatsNotifierHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$DashboardStatsNotifier = AsyncNotifier<DashboardStats>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
