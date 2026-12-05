import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../router/app_router.dart';
import '../router/client_router.dart';
import '../router/merchant_router.dart';
import '../../features/client/core/theme/app_colors.dart';
import '../../features/client/core/theme/app_text_styles.dart';
import '../../features/client/widgets/shared/loading_dots.dart';

/// Voile de chargement plein écran premium, avec effet glassmorphism et animations.
class LoadingOverlayService {
  static GlobalKey<NavigatorState> navigatorKey = rootNavigatorKey;
  static OverlayEntry? _overlayEntry;
  static _LoadingOverlayWidgetState? _currentState;

  static OverlayState? get _activeOverlay {
    for (final candidate in [
      navigatorKey,
      clientNavigatorKey,
      merchantNavigatorKey,
      rootNavigatorKey,
    ]) {
      final overlay = candidate.currentState?.overlay;
      if (overlay != null) return overlay;
    }
    return null;
  }

  /// Affiche le voile. Si déjà affiché, met à jour le message.
  static void show({String? message}) {
    if (_overlayEntry != null) {
      _currentState?.updateMessage(message);
      return;
    }

    final overlay = _activeOverlay;
    if (overlay == null) return;

    _overlayEntry = OverlayEntry(
      builder: (context) => _LoadingOverlayWidget(
        message: message,
        onStateCreated: (state) => _currentState = state,
      ),
    );
    overlay.insert(_overlayEntry!);
  }

  /// Masque le voile avec une animation fluide.
  static Future<void> hide() async {
    if (_overlayEntry == null) return;

    if (_currentState != null) {
      await _currentState?.hideAnimation();
    }

    try {
      _overlayEntry?.remove();
    } catch (_) {}
    _overlayEntry = null;
    _currentState = null;
  }

  /// Masque le voile immédiatement sans attendre l'animation de sortie
  /// (utile en cas d'erreur pour afficher le toast dans la même frame).
  static void hideImmediate() {
    if (_overlayEntry == null) return;
    try {
      _overlayEntry?.remove();
    } catch (_) {}
    _overlayEntry = null;
    _currentState = null;
  }
}

class _LoadingOverlayWidget extends StatefulWidget {
  final String? message;
  final ValueChanged<_LoadingOverlayWidgetState> onStateCreated;

  const _LoadingOverlayWidget({
    this.message,
    required this.onStateCreated,
  });

  @override
  State<_LoadingOverlayWidget> createState() => _LoadingOverlayWidgetState();
}

class _LoadingOverlayWidgetState extends State<_LoadingOverlayWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  String? _message;

  @override
  void initState() {
    super.initState();
    _message = widget.message;
    widget.onStateCreated(this);

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
    );
    _fadeAnimation =
        CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);

    _controller.forward();
  }

  void updateMessage(String? newMessage) {
    if (mounted && _message != newMessage) {
      setState(() {
        _message = newMessage;
      });
    }
  }

  Future<void> hideAnimation() async {
    if (mounted) {
      await _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final content = Container(
      color: AppColors.surfaceCard.withValues(alpha: kIsWeb ? 0.88 : 0.55),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted.withValues(alpha: 0.9),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.ink.withValues(alpha: 0.06),
                    blurRadius: 24,
                    spreadRadius: 8,
                  ),
                ],
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.2),
                  width: 1,
                ),
              ),
              child: const LoadingDots(
                  color: AppColors.primary, dotSize: 10),
            ),
            if (_message != null) ...[
              const SizedBox(height: 32),
              Text(
                _message!,
                style: AppTextStyles.bodyMedium(
                  color: AppColors.ink.withValues(alpha: 0.85),
                ).copyWith(
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.5,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );

    return Positioned.fill(
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: Material(
          color: Colors.transparent,
          // Sur Web/CanvasKit, le flou plein écran coûte cher à chaque frame
          // d'animation ; un voile translucide garde l'effet fluide et rapide.
          child: kIsWeb
              ? content
              : BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10.0, sigmaY: 10.0),
                  child: content,
                ),
        ),
      ),
    );
  }
}
