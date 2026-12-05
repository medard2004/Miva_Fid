import 'dart:ui';

/// Écoute le retour de focus de la fenêtre (no-op hors Web).
VoidCallback watchWindowFocus(VoidCallback onFocus) {
  return () {};
}
