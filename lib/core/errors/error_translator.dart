import '../api/core/api_exceptions.dart';
import 'app_error.dart';
import 'error_messages.dart';

/// Traduit toute erreur technique (API, réseau, plugin social) en messages
/// compréhensibles issus de [ErrorMessages].
///
/// Principe de sûreté : **aucun texte d'origine serveur n'est jamais réaffiché
/// tel quel.** Le message brut sert uniquement à *reconnaître* le problème par
/// détection de motif ; ce qui s'affiche vient toujours du catalogue. Si un cas
/// n'est pas reconnu, on retombe sur un message générique du catalogue plutôt
/// que de risquer une fuite technique.
class ErrorTranslator {
  ErrorTranslator._();

  /// Point d'entrée unique.
  static AppError translate(Object? error, {required ErrorContext context}) {
    if (error is ValidationException) {
      return _fromValidation(error, context);
    }
    if (error is UnauthorizedException) {
      return AppError.general(_unauthorizedMessage(context, error.message));
    }
    if (error is NetworkException) {
      if (error.isTimeout) {
        return AppError.general(
          context == ErrorContext.merchantForgotPassword ||
                  context == ErrorContext.forgotPassword
              ? ErrorMessages.forgotSendFailed
              : ErrorMessages.serverUnreachable,
        );
      }
      return AppError.general(ErrorMessages.noInternet);
    }
    if (error is ServerException) {
      return _fromServer(error, context);
    }
    return _fromUnknown(error, context);
  }

  // ── 422 : erreurs de validation, champ par champ ───────────────────────────

  static AppError _fromValidation(ValidationException e, ErrorContext context) {
    // 429 déguisé en erreur de champ (limitation de tentatives côté backend).
    if (e.statusCode == 429) {
      return AppError.general(ErrorMessages.tooManyAttempts);
    }

    // Détection prioritaire des conflits de méthode d'authentification (ex. OAuth
    // sur un compte déjà inscrit par mot de passe), même en réponse 422.
    final flatRaw = _normalize(e.message);
    if (_has(flatRaw, ['utilise un mot de passe'])) {
      return AppError.general(ErrorMessages.socialEmailUsesPassword);
    }
    if (_has(flatRaw, ['connexion google', 'utilise google'])) {
      return AppError.general(ErrorMessages.accountUsesGoogle);
    }
    if (_has(flatRaw, ['connexion apple', 'utilise apple'])) {
      return AppError.general(ErrorMessages.accountUsesApple);
    }

    final fields = <String, String>{};
    for (final entry in e.fieldErrors.entries) {
      final raw = entry.value.isNotEmpty ? entry.value.first : '';
      final norm = _normalize(raw);
      if (_has(norm, ['utilise un mot de passe'])) {
        return AppError.general(ErrorMessages.socialEmailUsesPassword);
      }
      if (_has(norm, ['connexion google', 'utilise google'])) {
        return AppError.general(ErrorMessages.accountUsesGoogle);
      }
      if (_has(norm, ['connexion apple', 'utilise apple'])) {
        return AppError.general(ErrorMessages.accountUsesApple);
      }
      final translated = _translateField(entry.key, raw, context);
      if (translated != null) fields[entry.key] = translated;
    }

    if (fields.isEmpty) {
      // Certains endpoints (verify-password, change-password) renvoient un
      // 422 « plat » — un message sans sac `errors` par champ — pour un mot
      // de passe actuel incorrect. Sans ce repli, le message générique du
      // contexte masquerait un message pourtant clair et déjà en catalogue.
      final raw = _normalize(e.message);
      if (_has(raw, ['mot de passe est incorrect', 'mot de passe actuel'])) {
        return AppError.general(ErrorMessages.passwordCurrentIncorrect);
      }
      if (_has(raw, ['doit etre different'])) {
        return AppError.general(ErrorMessages.passwordMustDiffer);
      }
      if (_has(raw, ['aucun destinataire'])) {
        return AppError.general(ErrorMessages.campaignNoRecipients);
      }
      if (_has(raw, ['plafond quotidien', 'destinataires atteint'])) {
        return AppError.general(ErrorMessages.campaignCapReached);
      }
      if (_has(raw, ['moins de 5 minutes', 'patientez un court instant'])) {
        return AppError.general(ErrorMessages.campaignWaitResend);
      }
      if (_has(raw, ['suspendu'])) {
        return AppError.general(ErrorMessages.campaignSuspended);
      }
      return AppError.general(_fallbackMessage(context));
    }

    // Un rejet anti-fraude ou une limitation ne se rattache pas utilement à un
    // champ : on le remonte en Toast, plus visible.
    final phoneMsg = fields['phone'];
    if (phoneMsg == ErrorMessages.phoneRisky && fields.length == 1) {
      return AppError.general(ErrorMessages.phoneRisky);
    }

    return AppError.fields(fields);
  }

  /// Reconnaît le problème à partir du message brut, puis retourne le message
  /// du catalogue correspondant au champ concerné.
  static String? _translateField(
    String field,
    String rawMessage,
    ErrorContext context,
  ) {
    final raw = _normalize(rawMessage);

    // Motifs transverses, du plus spécifique au plus général.
    if (_has(raw, ['risque de securite', 'security risk'])) {
      return ErrorMessages.phoneRisky;
    }
    if (_has(raw, ['trop de tentatives', 'too many attempts', 'throttle'])) {
      return ErrorMessages.tooManyAttempts;
    }
    if (_has(
        raw, ['deja utilise', 'deja associe', 'already been taken', 'taken'])) {
      return _takenMessage(field);
    }
    if (_has(raw, ['ne correspondent pas', 'confirmation', 'confirmed'])) {
      return ErrorMessages.passwordMismatch;
    }
    if (_has(raw, ['au moins 8', 'at least 8', 'min'])) {
      return ErrorMessages.passwordTooShort;
    }
    if (_has(raw, ['obligatoire', 'required', 'est requis'])) {
      return _requiredMessage(field);
    }
    if (context == ErrorContext.verifyOtp && _has(raw, ['incorrect'])) {
      return ErrorMessages.otpInvalid;
    }
    if (_has(raw, ['expire', 'expired'])) {
      return field == 'otp'
          ? ErrorMessages.otpExpired
          : ErrorMessages.resetSessionExpired;
    }
    if (_has(
        raw, ['incorrect', 'invalide', 'invalid', 'pas valide', 'format'])) {
      return _invalidMessage(field);
    }
    if (_has(raw, ['exists', 'existe pas', 'not found', 'introuvable'])) {
      return _invalidMessage(field);
    }

    // Motif non reconnu : message du catalogue propre au champ, jamais le brut.
    return _invalidMessage(field);
  }

  static String _takenMessage(String field) {
    switch (field) {
      case 'phone':
        return ErrorMessages.phoneTaken;
      case 'email':
        return ErrorMessages.emailTaken;
      case 'name':
        return ErrorMessages.commerceNameTaken;
      default:
        return ErrorMessages.fieldInvalid;
    }
  }

  static String _requiredMessage(String field) {
    switch (field) {
      case 'birthdate':
        return ErrorMessages.birthdateRequired;
      default:
        return ErrorMessages.fieldRequired;
    }
  }

  static String _invalidMessage(String field) {
    switch (field) {
      case 'phone':
        return ErrorMessages.phoneInvalid;
      case 'email':
        return ErrorMessages.emailInvalid;
      case 'password':
      case 'password_confirmation':
        return ErrorMessages.passwordTooShort;
      case 'current_password':
        return ErrorMessages.passwordIncorrect;
      case 'first_name':
      case 'last_name':
      case 'name':
        return ErrorMessages.nameInvalid;
      case 'birthdate':
        return ErrorMessages.birthdateInvalid;
      case 'avatar':
        return ErrorMessages.avatarInvalid;
      case 'otp':
        return ErrorMessages.otpFieldInvalid;
      default:
        return ErrorMessages.fieldInvalid;
    }
  }

  // ── 401 ────────────────────────────────────────────────────────────────────

  static String _unauthorizedMessage(ErrorContext context, String rawMessage) {
    switch (context) {
      case ErrorContext.login:
        // Le backend distingue déjà « aucun compte » (guide vers l'inscription),
        // « compte désactivé » (opérateur retiré de l'équipe — voir
        // `StaffAuthController::login`) et « mot de passe incorrect »
        // (identifiants à revérifier) : les trois sont volontairement
        // affichés différemment plutôt que fusionnés, sinon un opérateur
        // désactivé croit avoir simplement mal tapé son mot de passe.
        final raw = _normalize(rawMessage);
        if (_has(raw, ['desactive', 'deactivat'])) {
          return ErrorMessages.loginAccountDeactivated;
        }
        return _has(raw, ['aucun compte'])
            ? ErrorMessages.loginAccountNotFound
            : ErrorMessages.loginInvalidCredentials;
      case ErrorContext.merchantLogin:
        final raw = _normalize(rawMessage);
        if (_has(raw, ['desactive', 'deactivat'])) {
          return ErrorMessages.loginAccountDeactivated;
        }
        return _has(raw, ['aucun compte'])
            ? ErrorMessages.loginAccountNotFound
            : ErrorMessages.merchantLoginInvalidCredentials;
      case ErrorContext.socialLogin:
        return ErrorMessages.socialAccountNotFound;
      case ErrorContext.verifyPassword:
      case ErrorContext.changePassword:
        return ErrorMessages.passwordCurrentIncorrect;
      default:
        return ErrorMessages.sessionExpired;
    }
  }

  // ── Autres réponses serveur ────────────────────────────────────────────────

  static AppError _fromServer(ServerException e, ErrorContext context) {
    final status = e.statusCode ?? 0;
    final code = e.code;
    final raw = _normalize(e.message);

    if (code == 'otp_invalid') {
      return AppError.general(ErrorMessages.otpInvalid);
    }
    if (code == 'otp_expired') {
      return AppError.general(ErrorMessages.otpExpired);
    }
    if (code == 'otp_too_many_attempts') {
      return AppError.general(ErrorMessages.tooManyAttempts);
    }
    if (code == 'otp_delivery_failed') {
      return AppError.general(ErrorMessages.forgotSendFailed);
    }
    if (code == 'reset_session_expired') {
      return AppError.general(ErrorMessages.resetSessionExpired);
    }

    if (status == 429 || _has(raw, ['trop de tentatives', 'too many'])) {
      return AppError.general(ErrorMessages.tooManyAttempts);
    }
    if (_has(raw, ['connexion google', 'utilise google'])) {
      return AppError.general(ErrorMessages.accountUsesGoogle);
    }
    if (_has(raw, ['connexion apple', 'utilise apple'])) {
      return AppError.general(ErrorMessages.accountUsesApple);
    }
    if (_has(raw, ['utilise un mot de passe'])) {
      return AppError.general(ErrorMessages.socialEmailUsesPassword);
    }
    if (_has(raw, ['aucun destinataire'])) {
      return AppError.general(ErrorMessages.campaignNoRecipients);
    }
    if (_has(raw, ['plafond quotidien', 'destinataires atteint'])) {
      return AppError.general(ErrorMessages.campaignCapReached);
    }
    if (_has(raw, ['moins de 5 minutes', 'patientez un court instant'])) {
      return AppError.general(ErrorMessages.campaignWaitResend);
    }
    if (_has(raw, ['suspendu'])) {
      return AppError.general(ErrorMessages.campaignSuspended);
    }
    if (status == 401 || status == 403) {
      return AppError.general(_unauthorizedMessage(context, e.message));
    }

    // Compte inexistant : formulé selon l'écran.
    if (_has(raw, ['not found', 'introuvable', 'existe pas', 'aucun compte'])) {
      switch (context) {
        case ErrorContext.login:
        case ErrorContext.merchantLogin:
          return AppError.general(ErrorMessages.loginAccountNotFound);
        case ErrorContext.forgotPassword:
          return AppError.general(ErrorMessages.forgotAccountNotFound);
        case ErrorContext.merchantForgotPassword:
          return AppError.general(ErrorMessages.merchantForgotAccountNotFound);
        default:
          return AppError.general(_fallbackMessage(context));
      }
    }
    if (_has(raw, ['identifiants', 'credentials'])) {
      return AppError.general(
        context == ErrorContext.merchantLogin
            ? ErrorMessages.merchantLoginInvalidCredentials
            : ErrorMessages.loginInvalidCredentials,
      );
    }
    if (context == ErrorContext.verifyOtp && _has(raw, ['incorrect'])) {
      return AppError.general(ErrorMessages.otpInvalid);
    }
    if (_has(raw, ['expire', 'expired'])) {
      switch (context) {
        case ErrorContext.verifyOtp:
          return AppError.general(ErrorMessages.otpExpired);
        case ErrorContext.resetPassword:
          return AppError.general(ErrorMessages.resetSessionExpired);
        default:
          return AppError.general(ErrorMessages.sessionExpired);
      }
    }
    if (_has(raw, ['mot de passe est incorrect', 'mot de passe actuel'])) {
      return AppError.general(ErrorMessages.passwordCurrentIncorrect);
    }
    if (status >= 500) {
      if (context == ErrorContext.merchantForgotPassword ||
          context == ErrorContext.forgotPassword) {
        return AppError.general(ErrorMessages.forgotSendFailed);
      }
      return AppError.general(ErrorMessages.serverError);
    }

    return AppError.general(_fallbackMessage(context));
  }

  // ── Erreurs hors API (plugins sociaux, exceptions Dart) ────────────────────

  static AppError _fromUnknown(Object? error, ErrorContext context) {
    final raw = _normalize(error?.toString() ?? '');

    if (_has(raw, [
      'socket',
      'connection refused',
      'network',
      'network-request-failed',
      'failed host lookup',
    ])) {
      return AppError.general(ErrorMessages.serverUnreachable);
    }
    if (_has(raw, ['timeout', 'timed out'])) {
      return AppError.general(ErrorMessages.serverUnreachable);
    }
    if (_has(raw, ['too-many-requests', 'trop de tentatives'])) {
      return AppError.general(ErrorMessages.tooManyAttempts);
    }
    if (_has(raw, ['unauthorized-domain', 'unauthorized_domain'])) {
      return const AppError.general(
        'Domaine non autorisé dans Firebase Authentication. Ajoutez ce domaine dans la console Firebase.',
      );
    }
    if (_has(raw, ['popup-blocked', 'popup_blocked'])) {
      return const AppError.general(
        'La fenêtre de connexion Google a été bloquée par le navigateur. Sur iPhone : Réglages → Safari → désactivez « Bloquer les pop-ups », puis réessayez.',
      );
    }
    if (_has(raw, ['operation-not-allowed'])) {
      return const AppError.general(
        'La connexion Google n\'est pas activée dans Firebase Authentication.',
      );
    }
    if (_has(raw, ['account-exists-with-different-credential'])) {
      return AppError.general(ErrorMessages.socialEmailUsesPassword);
    }
    return AppError.general(_fallbackMessage(context));
  }

  /// Message de repli, toujours formulé selon l'écran en cours.
  static String _fallbackMessage(ErrorContext context) {
    switch (context) {
      case ErrorContext.login:
      case ErrorContext.merchantLogin:
        return ErrorMessages.loginFailed;
      case ErrorContext.socialLogin:
        return ErrorMessages.loginFailed;
      case ErrorContext.signup:
        return ErrorMessages.signupFailed;
      case ErrorContext.forgotPassword:
      case ErrorContext.merchantForgotPassword:
        return ErrorMessages.forgotSendFailed;
      case ErrorContext.verifyOtp:
        return ErrorMessages.otpInvalid;
      case ErrorContext.resetPassword:
        return ErrorMessages.resetFailed;
      case ErrorContext.completeProfile:
        return ErrorMessages.profileCompleteFailed;
      case ErrorContext.updateProfile:
        return ErrorMessages.profileSaveFailed;
      case ErrorContext.updateAvatar:
        return ErrorMessages.avatarUpdateFailed;
      case ErrorContext.verifyPassword:
      case ErrorContext.changePassword:
        return ErrorMessages.passwordChangeFailed;
      case ErrorContext.createLoyaltyProgram:
        return ErrorMessages.profileSaveFailed;
      case ErrorContext.manageTeam:
        return ErrorMessages.teamActionFailed;
      case ErrorContext.merchantSettings:
        return ErrorMessages.merchantSettingsFailed;
      case ErrorContext.merchantCampaign:
        return ErrorMessages.campaignFailed;
    }
  }

  /// Vrai si l'annulation vient de l'utilisateur (fermeture de la feuille
  /// Google/Apple) : ce n'est pas une erreur, on n'affiche rien.
  static bool isUserCancellation(Object? error) {
    final raw = _normalize(error?.toString() ?? '');
    return _has(raw, [
      'cancel',
      'canceled',
      'cancelled',
      'sign_in_canceled',
      'user_cancelled',
      'user_canceled',
      'popup-closed-by-user',
      'popup_closed_by_user',
      'annule',
      'aborted',
      'dismissed',
      'interrupted',
      '12501',
    ]);
  }

  // ── Utilitaires de détection ───────────────────────────────────────────────

  static bool _has(String haystack, List<String> needles) =>
      needles.any(haystack.contains);

  /// Minuscules + suppression des accents, pour que la détection fonctionne
  /// quelle que soit la casse ou l'accentuation du message reçu.
  static String _normalize(String input) {
    var s = input.toLowerCase();
    const accents = {
      'à': 'a',
      'â': 'a',
      'ä': 'a',
      'é': 'e',
      'è': 'e',
      'ê': 'e',
      'ë': 'e',
      'î': 'i',
      'ï': 'i',
      'ô': 'o',
      'ö': 'o',
      'ù': 'u',
      'û': 'u',
      'ü': 'u',
      'ç': 'c',
    };
    accents.forEach((k, v) => s = s.replaceAll(k, v));
    return s;
  }
}
