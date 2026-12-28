import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/services/web_back_guard.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/offline_banner.dart';
import '../../../core/widgets/web_push_prompt_banner.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../providers/merchant_ui_provider.dart';
import '../providers/merchant_auth_provider.dart';
import '../../client/providers/settings_provider.dart';

final merchantTabIndexProvider = StateProvider<int>((ref) => 0);

class MerchantShell extends ConsumerStatefulWidget {
  const MerchantShell({super.key, required this.navigationShell});
  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<MerchantShell> createState() => _MerchantShellState();
}

class _MerchantShellState extends ConsumerState<MerchantShell> {
  @override
  void initState() {
    super.initState();
    BackNavigationCoordinator.registerShellHandler(_handleBack);
  }

  @override
  void dispose() {
    BackNavigationCoordinator.unregisterShellHandler(_handleBack);
    super.dispose();
  }

  Future<bool> _handleBack() async {
    if (!mounted) return false;
    final currentIndex = widget.navigationShell.currentIndex;
    if (currentIndex != 2) {
      ref.read(merchantTabIndexProvider.notifier).state = 2;
      Router.neglect(context, () => widget.navigationShell.goBranch(2));
      return true;
    }
    return BackNavigationCoordinator.handleDoubleTapExit(context);
  }

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
    required int currentIndex,
    required WidgetRef ref,
  }) {
    final bool isActive = currentIndex == index;
    const activeColor = Color(0xFF5B50EC);
    final inactiveColor = AppColors.textSecondary;

    return Expanded(
      child: InkWell(
        onTap: () {
          ref.read(merchantTabIndexProvider.notifier).state = index;
          Router.neglect(context, () {
            widget.navigationShell.goBranch(
              index,
              initialLocation: index == currentIndex,
            );
          });
        },
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: isActive
                      ? activeColor.withValues(alpha: 0.12)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  isActive ? activeIcon : icon,
                  color: isActive ? activeColor : inactiveColor,
                  size: 20,
                ),
              ),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                    color: isActive ? activeColor : inactiveColor,
                    letterSpacing: 0.1,
                    height: 1.1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appBrightnessProvider);
    final t = AppLocalizations.of(context)!;
    final int currentIndex = widget.navigationShell.currentIndex;
    final hideNav = ref.watch(hideMerchantNavProvider);
    final isAdmin = ref.watch(isAdminProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final handled = await _handleBack();
        if (!handled) {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              const OfflineBanner(),
              const WebPushPromptBanner(),
              Expanded(child: widget.navigationShell),
            ],
          ),
        ),
        bottomNavigationBar: (hideNav || !isAdmin)
            ? null
            : DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  border: Border(
                    top: BorderSide(
                      color: AppColors.border.withValues(alpha: 0.6),
                      width: 0.6,
                    ),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 10,
                      offset: const Offset(0, -2),
                    ),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  child: SizedBox(
                    height: 60,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildNavItem(
                            index: 0,
                            icon: Icons.people_outline_rounded,
                            activeIcon: Icons.people_rounded,
                            label: t.merchantNavClients,
                            currentIndex: currentIndex,
                            ref: ref,
                          ),
                          _buildNavItem(
                            index: 1,
                            icon: Icons.bar_chart_rounded,
                            activeIcon: Icons.insert_chart_rounded,
                            label: t.merchantNavStats,
                            currentIndex: currentIndex,
                            ref: ref,
                          ),
                          _buildNavItem(
                            index: 2,
                            icon: Icons.qr_code_scanner_rounded,
                            activeIcon: Icons.qr_code_2_rounded,
                            label: t.merchantNavValidate,
                            currentIndex: currentIndex,
                            ref: ref,
                          ),
                          _buildNavItem(
                            index: 3,
                            icon: Icons.notifications_none_rounded,
                            activeIcon: Icons.notifications_rounded,
                            label: t.merchantNavSms,
                            currentIndex: currentIndex,
                            ref: ref,
                          ),
                          _buildNavItem(
                            index: 4,
                            icon: Icons.settings_outlined,
                            activeIcon: Icons.settings_rounded,
                            label: t.merchantNavSettings,
                            currentIndex: currentIndex,
                            ref: ref,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildNavItem(
                    index: 0,
                    icon: Icons.people_outline_rounded,
                    activeIcon: Icons.people_rounded,
                    label: t.merchantNavClients,
                    currentIndex: currentIndex,
                    ref: ref,
                  ),
                  _buildNavItem(
                    index: 1,
                    icon: Icons.bar_chart_rounded,
                    activeIcon: Icons.insert_chart_rounded,
                    label: t.merchantNavStats,
                    currentIndex: currentIndex,
                    ref: ref,
                  ),
                  _buildNavItem(
                    index: 2,
                    icon: Icons.qr_code_scanner_rounded,
                    activeIcon: Icons.qr_code_2_rounded,
                    label: t.merchantNavValidate,
                    currentIndex: currentIndex,
                    ref: ref,
                  ),
                  _buildNavItem(
                    index: 3,
                    icon: Icons.notifications_none_rounded,
                    activeIcon: Icons.notifications_rounded,
                    label: t.merchantNavSms,
                    currentIndex: currentIndex,
                    ref: ref,
                  ),
                  _buildNavItem(
                    index: 4,
                    icon: Icons.settings_outlined,
                    activeIcon: Icons.settings_rounded,
                    label: t.merchantNavSettings,
                    currentIndex: currentIndex,
                    ref: ref,
                  ),
                ],
              ),
            ),
      ),
    );
  }
}
