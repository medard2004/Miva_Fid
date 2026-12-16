import 'dart:async';
import 'dart:js_interop';

@JS('window.history.pushState')
external void _pushState(JSAny? data, JSString unused, JSString? url);

@JS('window.history.back')
external void _historyBack();

@JS('window.location.href')
external JSString get _locationHref;

@JS('window.addEventListener')
external void _addEventListener(JSString type, JSFunction listener);

@JS('window.removeEventListener')
external void _removeEventListener(JSString type, JSFunction listener);

JSFunction? _popStateListener;
bool _handlingPopState = false;
bool _armed = false;

void _armGuard() {
  if (_armed) return;
  _pushState('miva_back_guard'.toJS, ''.toJS, _locationHref);
  _armed = true;
}

/// Intercepte le bouton retour matériel/navigateur sur Web & PWA via
/// `popstate` afin d'appliquer un retour hiérarchique dans l'app au lieu de
/// quitter immédiatement ou de rejouer tout l'historique.
void installWebBackGuardImpl(Future<bool> Function() onBackPressed) {
  uninstallWebBackGuardImpl();
  _armGuard();

  _popStateListener = ((JSAny? _) {
    _armed = false;
    if (_handlingPopState) return;
    _handlingPopState = true;

    unawaited(
      onBackPressed().then((handled) {
        if (handled) {
          _armGuard();
        } else {
          uninstallWebBackGuardImpl();
          _historyBack();
        }
      }).whenComplete(() {
        _handlingPopState = false;
      }),
    );
  }).toJS;

  _addEventListener('popstate'.toJS, _popStateListener!);
}

void uninstallWebBackGuardImpl() {
  if (_popStateListener != null) {
    _removeEventListener('popstate'.toJS, _popStateListener!);
    _popStateListener = null;
  }
  _armed = false;
}
