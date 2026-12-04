import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/api/providers/api_providers.dart';
import '../../../core/cache/offline_cache_service.dart';
import 'merchant_auth_provider.dart';

part 'dashboard_stats_provider.g.dart';

class KpiData {
  const KpiData({required this.label, required this.value});
  final String label;
  final int value;
}

class ActivityItem {
  const ActivityItem({
    required this.clientName,
    required this.action,
    required this.time,
    required this.initials,
  });
  final String clientName;
  final String action;
  final String time;
  final String initials;
}

class DashboardStats {
  const DashboardStats({
    required this.totalClients,
    required this.stampsToday,
    this.stampsThisMonth = 0,
    this.qrWeekCount = 0,
    this.qrMonthCount = 0,
    this.qrNewClientsCount = 0,
    required this.activeRewards,
    required this.recentActivity,
    this.weeklyActivity = const [0, 0, 0, 0],
  });
  final int totalClients;
  final int stampsToday;
  final int stampsThisMonth;
  final int qrWeekCount;
  final int qrMonthCount;
  final int qrNewClientsCount;
  final int activeRewards;
  final List<ActivityItem> recentActivity;
  final List<int> weeklyActivity;

  List<KpiData> get kpiPills => [
        KpiData(label: 'Clients', value: totalClients),
        KpiData(label: 'Tampons auj.', value: stampsToday),
        KpiData(label: 'Récompenses', value: activeRewards),
      ];
}

/// Statistiques du dashboard marchand (`GET /merchant/stats`) : clientèle,
/// tampons du jour, récompenses en attente et dernières validations.
@riverpod
Future<DashboardStats> dashboardStats(DashboardStatsRef ref) async {
  final restaurant = ref.watch(
    merchantAuthProvider.select((s) => s.restaurant),
  );
  if (restaurant == null) {
    return const DashboardStats(
      totalClients: 0,
      stampsToday: 0,
      stampsThisMonth: 0,
      activeRewards: 0,
      recentActivity: [],
      weeklyActivity: [0, 0, 0, 0],
    );
  }

  final cache = ref.watch(offlineCacheServiceProvider);
  Map<String, dynamic> data;
  try {
    data = await ref.read(merchantDashboardServiceProvider).stats();
    await cache.saveMerchantStats(data);
  } catch (e) {
    final cached = await cache.getMerchantStats();
    if (cached != null) {
      data = cached;
    } else {
      rethrow;
    }
  }

  final activity = ((data['recent_activity'] as List?) ?? []).map((raw) {
    final entry = (raw as Map).cast<String, dynamic>();
    final name = entry['client_name'] as String? ?? 'Client';
    final parts = name.trim().split(' ');
    final initials = parts.length >= 2
        ? '${parts[0][0]}${parts[1][0]}'.toUpperCase()
        : (name.isNotEmpty ? name[0].toUpperCase() : '?');
    final dt =
        DateTime.tryParse(entry['at']?.toString() ?? '') ?? DateTime.now();
    final diff = DateTime.now().difference(dt);
    final timeStr = diff.inMinutes < 60
        ? 'il y a ${diff.inMinutes} min'
        : diff.inHours < 24
            ? 'il y a ${diff.inHours}h'
            : 'hier';
    return ActivityItem(
      clientName: name,
      action: entry['action'] as String? ?? 'Tampon accordé',
      time: timeStr,
      initials: initials,
    );
  }).toList();

  final rawWeekly = (data['weekly_activity'] as List?) ?? const [0, 0, 0, 0];
  final weekly = rawWeekly.map((e) => (e as num?)?.toInt() ?? 0).toList();

  return DashboardStats(
    totalClients: data['total_clients'] as int? ?? 0,
    stampsToday: data['stamps_today'] as int? ?? 0,
    stampsThisMonth: data['stamps_this_month'] as int? ?? 0,
    qrWeekCount: (data['qr_week_count'] as num?)?.toInt() ?? 0,
    qrMonthCount: (data['qr_month_count'] as num?)?.toInt() ?? 0,
    qrNewClientsCount: (data['qr_new_clients_count'] as num?)?.toInt() ?? 0,
    weeklyActivity: weekly.length >= 4 ? weekly.sublist(0, 4) : [0, 0, 0, 0],
    activeRewards: data['active_rewards'] as int? ?? 0,
    recentActivity: activity,
  );
}
