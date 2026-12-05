// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'clients_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$clientsNotifierHash() => r'8612d73ed0db25ba9f7e2d34c36512b57d4c599a';

/// Clientèle du commerce connecté (`GET /merchant/clients`, paginé).
///
/// Recherche, inactivité, niveau (clé canonique) et cycles terminés sont
/// filtrés côté serveur ; chaque changement de filtre repart de la page 1.
///
/// Copied from [ClientsNotifier].
@ProviderFor(ClientsNotifier)
final clientsNotifierProvider =
    AsyncNotifierProvider<ClientsNotifier, ClientsListState>.internal(
  ClientsNotifier.new,
  name: r'clientsNotifierProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$clientsNotifierHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$ClientsNotifier = AsyncNotifier<ClientsListState>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
