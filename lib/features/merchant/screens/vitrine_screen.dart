import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../../core/api/config/api_constants.dart';
import '../../../core/services/image_upload_service.dart';

import '../../../core/errors/app_error.dart';
import '../../../core/errors/error_translator.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/services/app_notification_service.dart';
import '../../../core/widgets/offline_action_guard.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../providers/merchant_provider.dart';
import '../providers/merchant_auth_provider.dart';
import '../../client/providers/settings_provider.dart';
import '../../onboarding/widgets/business_sector_picker_field.dart';

class VitrineScreen extends ConsumerStatefulWidget {
  const VitrineScreen({super.key});

  @override
  ConsumerState<VitrineScreen> createState() => _VitrineScreenState();
}

class _VitrineScreenState extends ConsumerState<VitrineScreen> {
  final _nameCtrl = TextEditingController();
  final _catCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addrCtrl = TextEditingController();
  bool _saving = false;
  bool _uploadingLogo = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final m = ref.read(merchantNotifierProvider).value;
      if (m != null) {
        _nameCtrl.text = m.name;
        _catCtrl.text = m.category;
        _descCtrl.text = m.description ?? '';
        _phoneCtrl.text = m.phone ?? '';
        _addrCtrl.text = m.address ?? '';
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _catCtrl.dispose();
    _descCtrl.dispose();
    _phoneCtrl.dispose();
    _addrCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickLogo() async {
    try {
      final picked = await ImageUploadService.pickAndCropImage(
        context,
        aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
        maxWidth: 1024,
        maxHeight: 1024,
      );
      if (!mounted || picked == null) return;

      setState(() => _uploadingLogo = true);
      final ok = await ref
          .read(merchantAuthProvider.notifier)
          .uploadLogo(picked.bytes);
      if (!mounted) return;
      if (!ok) {
        AppNotificationService.showError(
          AppLocalizations.of(context)!.merchantVitrineLogoUploadError,
        );
      } else {
        ref.invalidate(merchantNotifierProvider);
      }
    } on ImageValidationException catch (e) {
      if (mounted) AppNotificationService.showError(e.message);
    } catch (_) {
      if (mounted) {
        AppNotificationService.showError(
          AppLocalizations.of(context)!.merchantVitrineLogoUploadError,
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingLogo = false);
    }
  }

  Future<void> _removeLogo() async {
    setState(() => _uploadingLogo = true);
    final ok = await ref.read(merchantAuthProvider.notifier).deleteLogo();
    if (!mounted) return;
    if (!ok) {
      AppNotificationService.showError(AppLocalizations.of(context)!.merchantVitrineLogoRemoveError);
    } else {
      ref.invalidate(merchantNotifierProvider);
    }
    setState(() => _uploadingLogo = false);
  }

  Future<void> _save() async {
    if (!OfflineActionGuard.checkCanPerform(context, ref)) return;
    setState(() => _saving = true);
    try {
      await ref.read(merchantNotifierProvider.notifier).updateProgramme({
        'name': _nameCtrl.text.trim(),
        'category': _catCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim(),
        'address': _addrCtrl.text.trim(),
      });
      if (mounted) {
        AppNotificationService.showSuccess(AppLocalizations.of(context)!.merchantVitrineSaveSuccess);
        context.go('/merchant');
      }
    } catch (e) {
      if (mounted) {
        final appError = ErrorTranslator.translate(e, context: ErrorContext.merchantSettings);
        AppNotificationService.showError(appError.displayMessage ?? AppLocalizations.of(context)!.merchantVitrineSaveError(''));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showPreviewSheet(BuildContext context, dynamic merchant) {
    final t = AppLocalizations.of(context)!;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(Sp.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Text(t.merchantVitrinePreviewTitle, style: AppTextStyles.h3()),
                const Spacer(),
                IconButton(
                  icon: const Icon(LucideIcons.x),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: Sp.md),
            _PreviewWidget(
              name: _nameCtrl.text,
              category: _catCtrl.text,
              description: _descCtrl.text,
              phone: _phoneCtrl.text,
              address: _addrCtrl.text,
              initials: merchant?.initials ?? 'RS',
            ),
            const SizedBox(height: Sp.md),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Ces ecrans peignent via les tokens statiques d'AppColors,
    // invisibles pour le systeme de dependances de Flutter : observer
    // la luminosite effective est leur seul declencheur de rebuild sur
    // une bascule clair/sombre.
    ref.watch(appBrightnessProvider);
    final t = AppLocalizations.of(context)!;
    final merchantAsync = ref.watch(merchantNotifierProvider);
    final merchant = merchantAsync.value;
    final account = ref.watch(merchantAuthProvider.select((s) => s.restaurant));

    // No duplicated header variables needed


    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          const SizedBox(height: Sp.sm),

            // 2. Title and "Aperçu" Button Row
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Sp.md),
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.merchantVitrineTitle,
                        style: AppTextStyles.h1().copyWith(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        t.merchantVitrineSubtitle,
                        style: AppTextStyles.caption().copyWith(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  OutlinedButton.icon(
                    onPressed: () => _showPreviewSheet(context, merchant),
                    style: OutlinedButton.styleFrom(
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      side: BorderSide(color: AppColors.border),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    icon: Icon(LucideIcons.eye, color: AppColors.textPrimary, size: 16),
                    label: Text(
                      t.merchantVitrinePreviewButton,
                      style: AppTextStyles.caption().copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ).animate().fadeIn(duration: 350.ms, delay: 80.ms).slideY(begin: 0.06, end: 0),
            const SizedBox(height: Sp.md),

            // 3. Scrollable Editor Form
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: Sp.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // URL link badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          const Icon(LucideIcons.globe, color: AppColors.merchant, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            account?.shortCode?.isNotEmpty == true
                                ? 'Code boutique : ${account!.shortCode}'
                                : 'Code boutique à venir',
                            style: AppTextStyles.labelBold().copyWith(
                              color: AppColors.merchant,
                            ),
                          ),
                          const Spacer(),
                          Icon(LucideIcons.externalLink, color: AppColors.textSecondary, size: 16),
                        ],
                      ),
                    ).animate().fadeIn(duration: 400.ms, delay: 150.ms).slideY(begin: 0.08, end: 0),
                    const SizedBox(height: Sp.lg),

                    // Section Photo de couverture
                    _SectionTitle(t.merchantVitrineCoverPhotoSection).animate().fadeIn(duration: 300.ms, delay: 220.ms),
                    const SizedBox(height: 6),
                    _buildLogoPicker(
                        ref.watch(merchantAuthProvider).restaurant?.logoUrl ??
                            merchant?.logoUrl,
                        t)
                        .animate()
                        .fadeIn(duration: 400.ms, delay: 260.ms)
                        .slideY(begin: 0.06, end: 0),
                    const SizedBox(height: Sp.lg),

                    // Section Informations
                    _SectionTitle(t.merchantVitrineInfoSection).animate().fadeIn(duration: 300.ms, delay: 330.ms),
                    const SizedBox(height: 8),
                    _buildInputLabel(t.merchantProfileBusinessNameLabel),
                    _buildTextField(_nameCtrl, 'Restaurant La Saveur'),
                    const SizedBox(height: 12),
                    _buildInputLabel(t.merchantProfileCategoryLabel),
                    BusinessSectorPickerField(
                      value: _catCtrl.text,
                      onChanged: (v) {
                        setState(() {
                          _catCtrl.text = v;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    _buildInputLabel(t.merchantProfileDescriptionLabel),
                    _buildTextField(_descCtrl, t.merchantVitrineDescriptionHint, maxLines: 3),
                    const SizedBox(height: Sp.lg),

                    // Section Contact & adresse
                    _SectionTitle(t.merchantVitrineContactAddressSection).animate().fadeIn(duration: 300.ms, delay: 400.ms),
                    const SizedBox(height: 8),
                    _buildIconLabel(LucideIcons.phone, t.merchantProfilePhoneLabel),
                    _buildTextField(_phoneCtrl, '+228 90 12 34 56', keyboardType: TextInputType.phone),
                    const SizedBox(height: 12),
                    _buildIconLabel(LucideIcons.mapPin, t.merchantProfileSectionAddress),
                    _buildTextField(_addrCtrl, 'Rue des Cocotiers, Lomé'),
                    const SizedBox(height: Sp.lg),

                    // Section Horaires
                    _SectionTitle(t.merchantVitrineHoursSection).animate().fadeIn(duration: 300.ms, delay: 460.ms),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(Sp.md),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: _buildHoursSection(account?.openingHours ?? const {}),
                    ).animate().fadeIn(duration: 400.ms, delay: 500.ms).slideY(begin: 0.05, end: 0),
                    const SizedBox(height: Sp.xl),
                  ],
                ),
              ),
            ),

            // 4. Sticky Bottom Action Button
            Container(
              padding: const EdgeInsets.symmetric(horizontal: Sp.md, vertical: Sp.sm),
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border(
                  top: BorderSide(color: AppColors.border, width: 0.5),
                ),
              ),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.merchant,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  icon: _saving
                      ? const SizedBox(
                          height: 16,
                          width: 16,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : const Icon(LucideIcons.upload, color: Colors.white, size: 18),
                  label: Text(
                    t.merchantVitrinePublishButton,
                    style: AppTextStyles.labelBold().copyWith(color: Colors.white),
                  ),
                ),
              ),
            ).animate().fadeIn(duration: 400.ms, delay: 550.ms).slideY(begin: 0.15, end: 0),
          ],
        ),
    );
  }

  static const _dayLabels = [
    ('mon', 'Lundi'),
    ('tue', 'Mardi'),
    ('wed', 'Mercredi'),
    ('thu', 'Jeudi'),
    ('fri', 'Vendredi'),
    ('sat', 'Samedi'),
    ('sun', 'Dimanche'),
  ];

  Widget _buildHoursSection(Map<String, dynamic> hours) {
    if (hours.isEmpty) {
      return Column(
        children: [
          Text(
            "Aucun horaire renseigné pour le moment.",
            style:
                AppTextStyles.caption().copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 6),
          InkWell(
            onTap: () => context.push('/merchant/more/hours'),
            child: Text(
              "Définir mes horaires",
              style: AppTextStyles.labelBold()
                  .copyWith(color: AppColors.merchant),
            ),
          ),
        ],
      );
    }

    return Column(
      children: _dayLabels.map((entry) {
        final (key, label) = entry;
        final day = hours[key];
        final isOpen = day is Map && day['open'] == true;
        return _HourRow(
          day: label,
          hours: isOpen ? "${day['from']} - ${day['to']}" : 'Fermé',
          isClosed: !isOpen,
        );
      }).toList(),
    );
  }

  Widget _buildLogoPicker(String? logoUrl, AppLocalizations t) {
    return GestureDetector(
      onTap: _uploadingLogo ? null : _pickLogo,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          children: [
            if (logoUrl == null || logoUrl.isEmpty)
              CustomPaint(
                painter: _DashedBorderPainter(
                  color: AppColors.border.withValues(alpha: 0.8),
                  borderRadius: 12,
                ),
                child: Container(
                  height: 120,
                  width: double.infinity,
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(LucideIcons.camera,
                          color: AppColors.textSecondary.withValues(alpha: 0.6), size: 28),
                      const SizedBox(height: 8),
                      Text(
                        t.merchantVitrineAddPhotoLabel,
                        style: AppTextStyles.caption().copyWith(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              CachedNetworkImage(
                imageUrl: ApiConstants.resolveMediaUrl(logoUrl),
                httpHeaders: ApiConstants.mediaHeaders(
                    ApiConstants.resolveMediaUrl(logoUrl)),
                imageRenderMethodForWeb: ApiConstants.webRenderMethodFor(
                    ApiConstants.resolveMediaUrl(logoUrl)),
                height: 120,
                width: double.infinity,
                fit: BoxFit.cover,
                placeholder: (context, url) => Container(
                  height: 120,
                  color: AppColors.background,
                  alignment: Alignment.center,
                  child: const CircularProgressIndicator(),
                ),
                errorWidget: (context, url, error) => Container(
                  height: 120,
                  color: AppColors.background,
                  alignment: Alignment.center,
                  child: Icon(LucideIcons.imageOff, color: AppColors.textSecondary),
                ),
              ),
            if (_uploadingLogo)
              Container(
                height: 120,
                width: double.infinity,
                color: Colors.black.withValues(alpha: 0.35),
                alignment: Alignment.center,
                child: const CircularProgressIndicator(color: Colors.white),
              ),
            if (!_uploadingLogo && logoUrl != null && logoUrl.isNotEmpty)
              Positioned(
                top: 6,
                right: 6,
                child: Material(
                  color: Colors.black.withValues(alpha: 0.5),
                  shape: const CircleBorder(),
                  child: IconButton(
                    icon: const Icon(LucideIcons.trash2, color: Colors.white, size: 16),
                    onPressed: _removeLogo,
                    tooltip: t.editProfilePhotoRemove,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    padding: EdgeInsets.zero,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.5,
          color: AppColors.textSecondary.withValues(alpha: 0.8),
        ),
      ),
    );
  }

  Widget _buildIconLabel(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(icon, size: 14, color: AppColors.textSecondary.withValues(alpha: 0.8)),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
              color: AppColors.textSecondary.withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField(
    TextEditingController ctrl,
    String hint, {
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: ctrl,
      maxLines: maxLines,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: AppColors.textSecondary.withValues(alpha: 0.4)),
        filled: true,
        fillColor: AppColors.background.withValues(alpha: 0.3),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: AppColors.border, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: AppColors.border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.merchant, width: 1.5),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: AppTextStyles.labelBold().copyWith(
        fontSize: 14,
        color: AppColors.textPrimary,
      ),
    );
  }
}

class _HourRow extends StatelessWidget {
  const _HourRow({required this.day, required this.hours, this.isClosed = false});
  final String day;
  final String hours;
  final bool isClosed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        children: [
          Text(
            day,
            style: AppTextStyles.bodyMd().copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const Spacer(),
          Text(
            hours,
            style: AppTextStyles.bodyMd().copyWith(
              color: isClosed ? AppColors.textSecondary.withValues(alpha: 0.6) : AppColors.textPrimary,
              fontWeight: isClosed ? FontWeight.w500 : FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

// Dashed Border Painter
class _DashedBorderPainter extends CustomPainter {
  _DashedBorderPainter({required this.color, this.borderRadius = 12});
  final Color color;
  final double borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, size.width, size.height),
        Radius.circular(borderRadius),
      ));

    const double dashWidth = 5.0;
    const double dashSpace = 3.0;

    for (final PathMetric metric in path.computeMetrics()) {
      double distance = 0.0;
      while (distance < metric.length) {
        final double nextDistance = distance + dashWidth;
        final Path extract = metric.extractPath(distance, nextDistance);
        canvas.drawPath(extract, paint);
        distance = nextDistance + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// Preview Screen Card Widget
class _PreviewWidget extends StatelessWidget {
  const _PreviewWidget({
    required this.name,
    required this.category,
    required this.description,
    required this.phone,
    required this.address,
    required this.initials,
  });

  final String name;
  final String category;
  final String description;
  final String phone;
  final String address;
  final String initials;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.hardEdge,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 120,
            color: AppColors.merchant,
            alignment: Alignment.center,
            child: const Icon(LucideIcons.utensils, color: Colors.white, size: 40),
          ),
          Padding(
            padding: const EdgeInsets.all(Sp.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: AppColors.merchant.withValues(alpha: 0.1),
                      child: Text(initials, style: const TextStyle(color: AppColors.merchant, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(width: Sp.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name.isEmpty ? 'La Saveur' : name, style: AppTextStyles.labelBold()),
                          Text(category.isEmpty ? 'Commerce' : category, style: AppTextStyles.caption()),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Sp.md),
                Text(description, style: AppTextStyles.caption()),
                const Divider(height: Sp.lg),
                Row(
                  children: [
                    Icon(LucideIcons.phone, size: 16, color: AppColors.textSecondary),
                    const SizedBox(width: 8),
                    Text(phone, style: AppTextStyles.caption()),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(LucideIcons.mapPin, size: 16, color: AppColors.textSecondary),
                    const SizedBox(width: 8),
                    Text(address, style: AppTextStyles.caption()),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

