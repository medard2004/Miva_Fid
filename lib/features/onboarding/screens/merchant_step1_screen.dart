import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:simple_icons/simple_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_input.dart';
import '../../../core/utils/social_links_helper.dart';
import '../../../core/services/app_notification_service.dart';
import '../../../core/errors/app_error.dart';
import '../../../core/errors/error_messages.dart';
import '../../../core/errors/error_translator.dart';
import '../providers/onboarding_provider.dart';
import '../utils/commerce_icons.dart';
import '../widgets/onboarding_progress_bar.dart';
import '../../client/providers/settings_provider.dart';
import '../../merchant/providers/merchant_auth_provider.dart';

// ── Country code model ────────────────────────────────────────────────────────
class _CountryCode {
  const _CountryCode({
    required this.flag,
    required this.name,
    required this.dialCode,
    required this.digitCount,
  });
  final String flag;
  final String name;
  final String dialCode; // e.g. "+228"
  final int digitCount;  // expected local number length
}

const List<_CountryCode> _countryList = [
  _CountryCode(flag: '\uD83C\uDDF9\uD83C\uDDEC', name: 'Togo',             dialCode: '+228', digitCount: 8),
  _CountryCode(flag: '\uD83C\uDDE7\uD83C\uDDEF', name: 'Bénin',            dialCode: '+229', digitCount: 8),
  _CountryCode(flag: '\uD83C\uDDEC\uD83C\uDDED', name: 'Ghana',            dialCode: '+233', digitCount: 9),
  _CountryCode(flag: '\uD83C\uDDE8\uD83C\uDDEE', name: 'Côte d\'Ivoire',  dialCode: '+225', digitCount: 10),
  _CountryCode(flag: '\uD83C\uDDF8\uD83C\uDDF3', name: 'Sénégal',          dialCode: '+221', digitCount: 9),
  _CountryCode(flag: '\uD83C\uDDF2\uD83C\uDDF1', name: 'Mali',             dialCode: '+223', digitCount: 8),
  _CountryCode(flag: '\uD83C\uDDE7\uD83C\uDDEB', name: 'Burkina Faso',     dialCode: '+226', digitCount: 8),
  _CountryCode(flag: '\uD83C\uDDF3\uD83C\uDDEA', name: 'Niger',            dialCode: '+227', digitCount: 8),
  _CountryCode(flag: '\uD83C\uDDE8\uD83C\uDDF2', name: 'Cameroun',         dialCode: '+237', digitCount: 9),
  _CountryCode(flag: '\uD83C\uDDE8\uD83C\uDDEC', name: 'Congo (RDC)',      dialCode: '+243', digitCount: 9),
  _CountryCode(flag: '\uD83C\uDDF3\uD83C\uDDEC', name: 'Nigeria',          dialCode: '+234', digitCount: 10),
  _CountryCode(flag: '\uD83C\uDDE6\uD83C\uDDF4', name: 'Angola',           dialCode: '+244', digitCount: 9),
  _CountryCode(flag: '\uD83C\uDDF2\uD83C\uDDE6', name: 'Maroc',            dialCode: '+212', digitCount: 9),
  _CountryCode(flag: '\uD83C\uDDE9\uD83C\uDDFF', name: 'Algérie',          dialCode: '+213', digitCount: 9),
  _CountryCode(flag: '\uD83C\uDDF9\uD83C\uDDF3', name: 'Tunisie',          dialCode: '+216', digitCount: 8),
  _CountryCode(flag: '\uD83C\uDDEB\uD83C\uDDF7', name: 'France',           dialCode: '+33',  digitCount: 9),
  _CountryCode(flag: '\uD83C\uDDE7\uD83C\uDDEA', name: 'Belgique',         dialCode: '+32',  digitCount: 9),
  _CountryCode(flag: '\uD83C\uDDE8\uD83C\uDDE6', name: 'Canada',           dialCode: '+1',   digitCount: 10),
  _CountryCode(flag: '\uD83C\uDDFA\uD83C\uDDF8', name: 'États-Unis',       dialCode: '+1',   digitCount: 10),
];


class MerchantStep1Screen extends ConsumerStatefulWidget {
  const MerchantStep1Screen({super.key});

  @override
  ConsumerState<MerchantStep1Screen> createState() =>
      _MerchantStep1ScreenState();
}

class _MerchantStep1ScreenState extends ConsumerState<MerchantStep1Screen> {
  final _formKey = GlobalKey<FormState>();
  late final _nameCtrl = TextEditingController();
  late final _phoneCtrl = TextEditingController();
  late final _customCategoryCtrl = TextEditingController();
  late final _whatsappCtrl = TextEditingController();
  late final _instagramCtrl = TextEditingController();
  late final _facebookCtrl = TextEditingController();
  late final _tiktokCtrl = TextEditingController();
  late final _xCtrl = TextEditingController();
  late final _websiteCtrl = TextEditingController();
  bool _isCustomCategory = false;
  bool _socialsExpanded = false;

  // Country code picker state — Togo by default
  _CountryCode _selectedCountry = _countryList.first;

  static const List<String> _categories = [
    'Supérette',
    'Salon de coiffure',
    'Salon de beauté',
    'Pâtisserie',
    'Pharmacie',
    'Hôtel',
    'Restaurant',
    'Boutique',
    'Autre',
  ];

  @override
  void initState() {
    super.initState();
    final state = ref.read(onboardingNotifierProvider);
    _nameCtrl.text = state.commerceName;
    // `state.phone` stocke l'indicatif ET le numéro concaténés (voir `_next`,
    // "${dialCode} ${numéro}") — sans ce découpage, un retour sur cet écran
    // réinjectait la chaîne complète dans un champ censé ne contenir que les
    // chiffres locaux, et le pays retombait toujours sur le premier de la
    // liste au lieu de celui réellement choisi.
    if (state.phone.isNotEmpty) {
      final matchingCountry = _countryList
          .where((c) => state.phone.startsWith('${c.dialCode} '))
          .fold<_CountryCode?>(
              null,
              (best, c) => best == null || c.dialCode.length > best.dialCode.length
                  ? c
                  : best);
      if (matchingCountry != null) {
        _selectedCountry = matchingCountry;
        _phoneCtrl.text = state.phone.substring(matchingCountry.dialCode.length + 1);
      } else {
        _phoneCtrl.text = state.phone;
      }
    }
    _whatsappCtrl.text = state.whatsapp;
    _instagramCtrl.text = state.instagram;
    _facebookCtrl.text = state.facebook;
    _tiktokCtrl.text = state.tiktok;
    _xCtrl.text = state.x;
    _websiteCtrl.text = state.website;
    _socialsExpanded = state.whatsapp.isNotEmpty ||
        state.instagram.isNotEmpty ||
        state.facebook.isNotEmpty ||
        state.tiktok.isNotEmpty ||
        state.x.isNotEmpty ||
        state.website.isNotEmpty;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _customCategoryCtrl.dispose();
    _whatsappCtrl.dispose();
    _instagramCtrl.dispose();
    _facebookCtrl.dispose();
    _tiktokCtrl.dispose();
    _xCtrl.dispose();
    _websiteCtrl.dispose();
    super.dispose();
  }

  bool _submitting = false;

  Future<void> _next() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final notifier = ref.read(onboardingNotifierProvider.notifier);
    notifier.setCommerceName(_nameCtrl.text.trim());
    // Save phone with dial code prefix
    notifier.setPhone('${_selectedCountry.dialCode} ${_phoneCtrl.text.trim()}');
    notifier.setWhatsapp(
        SocialLinksHelper.normalize('whatsapp', _whatsappCtrl.text));
    notifier.setInstagram(
        SocialLinksHelper.normalize('instagram', _instagramCtrl.text));
    notifier.setFacebook(
        SocialLinksHelper.normalize('facebook', _facebookCtrl.text));
    notifier.setTiktok(
        SocialLinksHelper.normalize('tiktok', _tiktokCtrl.text));
    notifier.setX(SocialLinksHelper.normalize('x', _xCtrl.text));
    notifier.setWebsite(
        SocialLinksHelper.normalize('website', _websiteCtrl.text));
    // If the user typed a custom category, use it instead of "Autre"
    if (_isCustomCategory && _customCategoryCtrl.text.trim().isNotEmpty) {
      notifier.setCommerceType(_customCategoryCtrl.text.trim());
    }

    final isAuthenticated = ref.read(merchantAuthProvider).isAuthenticated;

    setState(() => _submitting = true);
    final ok = isAuthenticated
        ? await notifier.submitBusinessInfo()
        : await notifier.validateStep1();
    if (!mounted) return;
    setState(() => _submitting = false);

    if (ok) {
      context.go('/auth/merchant/step2');
    } else {
      final error = ref.read(merchantAuthProvider).lastError;
      final appError = ErrorTranslator.translate(error, context: ErrorContext.updateProfile);
      final message = appError.hasFieldErrors
          ? appError.fieldErrors.values.join('\n')
          : appError.displayMessage ?? ErrorMessages.profileSaveFailed;
      AppNotificationService.showError(message);
    }
  }

  // ── Country picker bottom sheet ───────────────────────────────────────────
  void _showCountryPicker() {
    final searchCtrl = TextEditingController();
    List<_CountryCode> filtered = List.from(_countryList);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.70,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  // Handle
                  const SizedBox(height: 10),
                  Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: Sp.md),

                  // Title
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Sp.md),
                    child: Row(
                      children: [
                        Text(
                          'Code pays',
                          style: AppTextStyles.h3().copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: const Icon(LucideIcons.x, size: 20),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),

                  // Search field
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Sp.md,
                      vertical: Sp.sm,
                    ),
                    child: TextField(
                      controller: searchCtrl,
                      onChanged: (q) {
                        setModalState(() {
                          filtered = _countryList
                              .where((c) =>
                                  c.name.toLowerCase().contains(q.toLowerCase()) ||
                                  c.dialCode.contains(q))
                              .toList();
                        });
                      },
                      decoration: InputDecoration(
                        hintText: 'Rechercher un pays...',
                        hintStyle: AppTextStyles.bodyMd().copyWith(
                          color: AppColors.textSecondary,
                        ),
                        prefixIcon: Icon(
                          LucideIcons.search,
                          color: AppColors.textSecondary,
                          size: 20,
                        ),
                        filled: true,
                        fillColor: AppColors.background,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),

                  // Country list
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: Sp.sm),
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final c = filtered[i];
                        final isSelected = c.dialCode == _selectedCountry.dialCode &&
                            c.name == _selectedCountry.name;
                        return ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          leading: Text(
                            c.flag,
                            style: const TextStyle(fontSize: 24),
                          ),
                          title: Text(
                            c.name,
                            style: AppTextStyles.bodyMd().copyWith(
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                              color: isSelected
                                  ? AppColors.merchant
                                  : AppColors.textPrimary,
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                c.dialCode,
                                style: AppTextStyles.bodyMd().copyWith(
                                  color: AppColors.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (isSelected) ...[
                                const SizedBox(width: 6),
                                const Icon(
                                  LucideIcons.circleCheck,
                                  color: AppColors.merchant,
                                  size: 18,
                                ),
                              ],
                            ],
                          ),
                          onTap: () {
                            setState(() {
                              _selectedCountry = c;
                              // Clear phone digits when switching country
                              _phoneCtrl.clear();
                            });
                            Navigator.pop(ctx);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }


  Widget _buildFieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Sp.xs, top: Sp.md),
      child: RichText(
        text: TextSpan(
          style: AppTextStyles.bodyMd().copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
          children: [
            TextSpan(text: label),
            const TextSpan(
              text: ' *',
              style: TextStyle(color: AppColors.danger),
            ),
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
    final state = ref.watch(onboardingNotifierProvider);

    final inputDecorationTheme = InputDecoration(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      filled: true,
      fillColor: AppColors.surface,
      border: OutlineInputBorder(
        borderRadius: Rd.input,
        borderSide: BorderSide(color: AppColors.border, width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: Rd.input,
        borderSide: BorderSide(color: AppColors.border, width: 1.5),
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: Rd.input,
        borderSide: BorderSide(color: AppColors.merchant, width: 2),
      ),
      errorBorder: const OutlineInputBorder(
        borderRadius: Rd.input,
        borderSide: BorderSide(color: AppColors.danger, width: 1.5),
      ),
      focusedErrorBorder: const OutlineInputBorder(
        borderRadius: Rd.input,
        borderSide: BorderSide(color: AppColors.danger, width: 2),
      ),
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              OnboardingProgressBar(
                current: 1,
                total: 4,
                showBackButton: true,
                onBack: () => context.go('/auth/merchant/auth'),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(Sp.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: Sp.md),
                      Text(
                        'Votre commerce',
                        style: AppTextStyles.h1().copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: Sp.lg),

                      // 1. Nom du commerce *
                      _buildFieldLabel('Nom du commerce'),
                      TextFormField(
                        controller: _nameCtrl,
                        textInputAction: TextInputAction.next,
                        style: AppTextStyles.bodyMd().copyWith(color: AppColors.textPrimary),
                        onChanged: (v) => ref
                            .read(onboardingNotifierProvider.notifier)
                            .setCommerceName(v.trim()),
                        decoration: inputDecorationTheme.copyWith(
                          hintText: 'Ex : Restaurant La Belle',
                          hintStyle: AppTextStyles.bodyMd().copyWith(
                            color: AppColors.textSecondary.withValues(alpha: 0.6),
                          ),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Veuillez renseigner le nom de votre commerce'
                            : null,
                      ),

                       // 2. Catégorie *
                      _buildFieldLabel('Catégorie'),
                      DropdownButtonFormField<String>(
                        initialValue: _isCustomCategory
                            ? 'Autre'
                            : (state.commerceType.isEmpty ? null : state.commerceType),
                        items: _categories
                            .map((c) => DropdownMenuItem(
                                  value: c,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        c,
                                        style: AppTextStyles.bodyMd()
                                            .copyWith(color: AppColors.textPrimary),
                                      ),
                                      Icon(
                                        iconForCommerceType(c),
                                        size: 18,
                                        color: AppColors.merchant,
                                      ),
                                    ],
                                  ),
                                ))
                            .toList(),
                        selectedItemBuilder: (context) => _categories
                            .map((c) => Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      c,
                                      style: AppTextStyles.bodyMd()
                                          .copyWith(color: AppColors.textPrimary),
                                    ),
                                    Icon(
                                      iconForCommerceType(c),
                                      size: 16,
                                      color: AppColors.merchant,
                                    ),
                                  ],
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setState(() {
                              _isCustomCategory = v == 'Autre';
                              if (!_isCustomCategory) {
                                _customCategoryCtrl.clear();
                              }
                            });
                            ref
                                .read(onboardingNotifierProvider.notifier)
                                .setCommerceType(v);
                          }
                        },
                        hint: Text(
                          'Sélectionnez une catégorie',
                          style: AppTextStyles.bodyMd().copyWith(
                            color: AppColors.textSecondary.withValues(alpha: 0.6),
                          ),
                        ),
                        icon: Icon(
                          LucideIcons.chevronDown,
                          color: AppColors.textSecondary,
                        ),
                        validator: (v) => v == null
                            ? 'Veuillez sélectionner une catégorie'
                            : null,
                        style: AppTextStyles.bodyMd().copyWith(color: AppColors.textPrimary),
                        decoration: inputDecorationTheme,
                        dropdownColor: AppColors.surface,
                        borderRadius: Rd.card,
                      ),

                      // 2b. Custom category field (shown only when "Autre" is selected)
                      AnimatedSize(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOutCubic,
                        child: _isCustomCategory
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: Sp.sm),
                                  TextFormField(
                                    controller: _customCategoryCtrl,
                                    autofocus: true,
                                    textInputAction: TextInputAction.next,
                                    style: AppTextStyles.bodyMd().copyWith(
                                      color: AppColors.textPrimary,
                                    ),
                                    decoration: inputDecorationTheme.copyWith(
                                      hintText: 'Ex : Bijouterie, Librairie…',
                                      hintStyle: AppTextStyles.bodyMd().copyWith(
                                        color: AppColors.textSecondary.withValues(alpha: 0.6),
                                      ),
                                      prefixIcon: const Icon(
                                        LucideIcons.pencil,
                                        size: 18,
                                        color: AppColors.merchant,
                                      ),
                                      enabledBorder: const OutlineInputBorder(
                                        borderRadius: Rd.input,
                                        borderSide: BorderSide(
                                          color: AppColors.merchant,
                                          width: 1.5,
                                        ),
                                      ),
                                    ),
                                    validator: (v) {
                                      if (_isCustomCategory &&
                                          (v == null || v.trim().isEmpty)) {
                                        return 'Veuillez préciser le type de commerce';
                                      }
                                      return null;
                                    },
                                  ),
                                ],
                              )
                            : const SizedBox.shrink(),
                      ),

                      // 3. Téléphone
                      _buildFieldLabel('Téléphone'),
                      TextFormField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.done,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(
                            _selectedCountry.digitCount,
                          ),
                        ],
                        style: AppTextStyles.bodyMd()
                            .copyWith(color: AppColors.textPrimary),
                        decoration: inputDecorationTheme.copyWith(
                          hintText: List.filled(
                            _selectedCountry.digitCount,
                            '0',
                          ).join(' '),
                          hintStyle: AppTextStyles.bodyMd().copyWith(
                            color: AppColors.textSecondary
                                .withValues(alpha: 0.6),
                          ),
                          // Tappable country code prefix
                          prefixIcon: GestureDetector(
                            onTap: _showCountryPicker,
                            child: Container(
                              margin: const EdgeInsets.only(
                                left: 4,
                                right: 4,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.background,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _selectedCountry.flag,
                                    style:
                                        const TextStyle(fontSize: 18),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _selectedCountry.dialCode,
                                    style:
                                        AppTextStyles.bodyMd().copyWith(
                                      color: AppColors.textPrimary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                  Icon(
                                    LucideIcons.chevronDown,
                                    size: 14,
                                    color: AppColors.textSecondary,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          prefixIconConstraints: const BoxConstraints(
                            minWidth: 0,
                            minHeight: 0,
                          ),
                        ),
                        validator: (v) {
                          final value = v?.trim() ?? '';
                          if (value.isEmpty) {
                            return 'Veuillez renseigner le téléphone de votre commerce';
                          }
                          if (value.length != _selectedCountry.digitCount) {
                            return 'Le numéro doit contenir ${_selectedCountry.digitCount} chiffres pour ${_selectedCountry.name}';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: Sp.lg),

                      // 5. Réseaux sociaux — optionnel, replié par défaut
                      GestureDetector(
                        onTap: () => setState(() => _socialsExpanded = !_socialsExpanded),
                        child: Row(
                          children: [
                            const Icon(LucideIcons.share2, size: 16, color: AppColors.merchant),
                            const SizedBox(width: Sp.xs),
                            Expanded(
                              child: Text(
                                'Réseaux sociaux',
                                style: AppTextStyles.labelBold(),
                              ),
                            ),
                            Text(
                              'Optionnel',
                              style: AppTextStyles.caption().copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(width: Sp.xs),
                            AnimatedRotation(
                              turns: _socialsExpanded ? 0.5 : 0,
                              duration: const Duration(milliseconds: 200),
                              child: Icon(
                                LucideIcons.chevronDown,
                                size: 18,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topCenter,
                        child: _socialsExpanded
                            ? Padding(
                                padding: const EdgeInsets.only(top: Sp.sm),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Renseignez simplement vos pseudos ou noms de page. Les liens de redirection directs seront générés automatiquement.',
                                      style: AppTextStyles.caption().copyWith(
                                        color: AppColors.textSecondary,
                                        height: 1.3,
                                      ),
                                    ),
                                    const SizedBox(height: Sp.sm),
                                    _OnboardingSocialField(
                                      platform: 'whatsapp',
                                      label: 'WhatsApp',
                                      hint: '+228 90 00 00 00 ou lien wa.me',
                                      controller: _whatsappCtrl,
                                      icon: SimpleIcons.whatsapp,
                                      iconColor: const Color(0xFF25D366),
                                      keyboardType: TextInputType.phone,
                                    ),
                                    _OnboardingSocialField(
                                      platform: 'instagram',
                                      label: 'Instagram',
                                      hint: '@chic_coin ou lien instagram.com/...',
                                      controller: _instagramCtrl,
                                      icon: SimpleIcons.instagram,
                                      iconColor: const Color(0xFFE1306C),
                                    ),
                                    _OnboardingSocialField(
                                      platform: 'facebook',
                                      label: 'Facebook',
                                      hint: 'chez_awa ou lien facebook.com/...',
                                      controller: _facebookCtrl,
                                      icon: SimpleIcons.facebook,
                                      iconColor: const Color(0xFF1877F2),
                                      keyboardType: TextInputType.url,
                                    ),
                                    _OnboardingSocialField(
                                      platform: 'tiktok',
                                      label: 'TikTok',
                                      hint: '@chez_x ou lien tiktok.com/...',
                                      controller: _tiktokCtrl,
                                      icon: SimpleIcons.tiktok,
                                      iconColor: const Color(0xFF0F172A),
                                    ),
                                    _OnboardingSocialField(
                                      platform: 'x',
                                      label: 'X (Twitter)',
                                      hint: '@chez_x ou lien x.com/...',
                                      controller: _xCtrl,
                                      icon: SimpleIcons.x,
                                      iconColor: const Color(0xFF0F172A),
                                    ),
                                    _OnboardingSocialField(
                                      platform: 'website',
                                      label: 'Site web',
                                      hint: 'https://moncommerce.com',
                                      controller: _websiteCtrl,
                                      icon: LucideIcons.globe,
                                      iconColor: const Color(0xFF2563EB),
                                      keyboardType: TextInputType.url,
                                    ),
                                  ],
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  Sp.md,
                  0,
                  Sp.md,
                  MediaQuery.of(context).padding.bottom + Sp.md,
                ),
                child: AppButton.merchant(
                  'Continuer',
                  onPressed: _next,
                  icon: LucideIcons.arrowRight,
                  loading: _submitting,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnboardingSocialField extends StatefulWidget {
  final String platform;
  final String label;
  final String hint;
  final TextEditingController controller;
  final IconData icon;
  final Color iconColor;
  final TextInputType? keyboardType;

  const _OnboardingSocialField({
    required this.platform,
    required this.label,
    required this.hint,
    required this.controller,
    required this.icon,
    required this.iconColor,
    this.keyboardType,
  });

  @override
  State<_OnboardingSocialField> createState() => _OnboardingSocialFieldState();
}

class _OnboardingSocialFieldState extends State<_OnboardingSocialField> {
  @override
  Widget build(BuildContext context) {
    final text = widget.controller.text.trim();
    final isValid =
        text.isNotEmpty && SocialLinksHelper.validate(widget.platform, text) == null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppInput(
          label: widget.label,
          hint: widget.hint,
          controller: widget.controller,
          prefixIcon: widget.icon,
          prefixIconColor: widget.iconColor,
          keyboardType: widget.keyboardType,
          accentColor: AppColors.merchant,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: (val) => SocialLinksHelper.validate(
            widget.platform,
            val ?? '',
          ),
          onChanged: (_) => setState(() {}),
        ),
        if (isValid) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 10, left: 4, right: 4),
            child: Row(
              children: [
                Icon(LucideIcons.link, size: 12, color: widget.iconColor),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    SocialLinksHelper.previewLabel(widget.platform, text),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: widget.iconColor,
                    ),
                  ),
                ),
                InkWell(
                  onTap: () => SocialLinksHelper.launchTest(widget.platform, text),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Tester',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: widget.iconColor,
                          ),
                        ),
                        const SizedBox(width: 3),
                        Icon(LucideIcons.externalLink, size: 11, color: widget.iconColor),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
