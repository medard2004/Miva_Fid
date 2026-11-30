import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../providers/qr_admin_auth_provider.dart';
import 'qr_scan_and_assign_screen.dart';
import 'qr_unused_screen.dart';
import 'qr_used_screen.dart';

/// Shell principal de l'espace Gestionnaire de QR Codes avec 3 onglets dédiés.
class QrAdminShellScreen extends ConsumerStatefulWidget {
  const QrAdminShellScreen({super.key});

  @override
  ConsumerState<QrAdminShellScreen> createState() => _QrAdminShellScreenState();
}

class _QrAdminShellScreenState extends ConsumerState<QrAdminShellScreen> {
  int _currentIndex = 0;

  final List<Widget> _pages = const [
    QrScanAndAssignScreen(), // Onglet 1 : Scanner & Lier
    QrUnusedScreen(),        // Onglet 2 : QR Vides & Générateur
    QrUsedScreen(),          // Onglet 3 : QR Utilisés & Liens
  ];

  final List<String> _titles = const [
    'Scanner & Lier',
    'QR Codes Vides & Lots',
    'QR Codes Utilisés',
  ];

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Déconnexion'),
        content: const Text(
          'Voulez-vous vous déconnecter de l\'espace Gestionnaire de QR Codes ?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Se déconnecter'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(qrAdminAuthProvider.notifier).logout();
      if (mounted) {
        context.go('/qr-admin/login');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          _titles[_currentIndex],
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Se déconnecter',
            icon: const Icon(LucideIcons.logOut, size: 20, color: AppColors.danger),
            onPressed: _logout,
          ),
        ],
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: _pages,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border(
            top: BorderSide(color: AppColors.border.withValues(alpha: 0.6)),
          ),
        ),
        child: SafeArea(
          top: false,
          child: BottomNavigationBar(
            currentIndex: _currentIndex,
            onTap: (index) => setState(() => _currentIndex = index),
            backgroundColor: Colors.transparent,
            elevation: 0,
            selectedItemColor: const Color(0xFF7C3AED),
            unselectedItemColor: AppColors.textSecondary,
            selectedLabelStyle:
                const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
            unselectedLabelStyle: const TextStyle(fontSize: 11),
            type: BottomNavigationBarType.fixed,
            items: const [
              BottomNavigationBarItem(
                icon: Icon(LucideIcons.scanLine),
                activeIcon: Icon(LucideIcons.scanLine, color: Color(0xFF7C3AED)),
                label: 'Scanner & Lier',
              ),
              BottomNavigationBarItem(
                icon: Icon(LucideIcons.box),
                activeIcon: Icon(LucideIcons.box, color: Color(0xFF7C3AED)),
                label: 'QR Vides',
              ),
              BottomNavigationBarItem(
                icon: Icon(LucideIcons.checkCircle2),
                activeIcon: Icon(LucideIcons.checkCircle2, color: Color(0xFF7C3AED)),
                label: 'QR Utilisés',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
