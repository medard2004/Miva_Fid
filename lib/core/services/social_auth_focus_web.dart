import 'dart:js_interop';
import 'dart:ui';

@JS('window.addEventListener')
external void _addEventListener(JSString type, JSFunction listener);

@JS('window.removeEventListener')
external void _removeEventListener(JSString type, JSFunction listener);

@JS('document.addEventListener')
external void _addDocEventListener(JSString type, JSFunction listener);

@JS('document.removeEventListener')
external void _removeDocEventListener(JSString type, JSFunction listener);

@JS('document.visibilityState')
external JSString get _visibilityState;

/// Écoute le retour de focus de la fenêtre ou la réapparition de l'onglet
/// (pour détecter la fermeture d'une popup OAuth sur Web desktop et mobile).
/// Retourne une fonction de nettoyage à appeler dans `finally`.
VoidCallback watchWindowFocus(VoidCallback onFocus) {
  late final JSFunction focusListener;
  late final JSFunction visListener;

  focusListener = ((JSAny? _) {
    onFocus();
  }).toJS;

  visListener = ((JSAny? _) {
    if (_visibilityState.toDart == 'visible') {
      onFocus();
    }
  }).toJS;

  _addEventListener('focus'.toJS, focusListener);
  _addDocEventListener('visibilitychange'.toJS, visListener);

  return () {
    _removeEventListener('focus'.toJS, focusListener);
    _removeDocEventListener('visibilitychange'.toJS, visListener);
  };
}
