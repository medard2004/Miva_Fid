import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Liste officielle des 9 secteurs d'activité Miva Fid (ordre produit).
const List<String> kBusinessSectors = [
  'Restauration',
  'Hôtellerie et hébergement',
  'Beauté et bien-être',
  'Mode et habillement',
  'Commerce et distribution',
  'Loisirs et divertissement',
  'Sport et fitness',
  'Services et prestations',
  'Autres activités',
];

/// Icône représentative d'un secteur d'activité ou d'une catégorie historique —
/// utilisée dans les sélecteurs marchand et sur les badges de carte.
IconData iconForCommerceType(String type) {
  switch (type) {
    case 'Restauration':
    case 'Restaurant':
      return LucideIcons.utensils;
    case 'Hôtellerie et hébergement':
    case 'Hôtel':
      return LucideIcons.bedDouble;
    case 'Beauté et bien-être':
    case 'Salon':
    case 'Salon de coiffure':
    case 'Salon de beauté':
      return LucideIcons.sparkles;
    case 'Mode et habillement':
    case 'Boutique':
      return LucideIcons.shirt;
    case 'Commerce et distribution':
    case 'Supérette':
      return LucideIcons.shoppingCart;
    case 'Loisirs et divertissement':
      return LucideIcons.ticket;
    case 'Sport et fitness':
      return LucideIcons.dumbbell;
    case 'Services et prestations':
      return LucideIcons.briefcase;
    case 'Autres activités':
      return LucideIcons.layoutGrid;
    case 'Café':
    case 'Pâtisserie':
      return LucideIcons.coffee;
    case 'Pharmacie':
      return LucideIcons.pill;
    default:
      return LucideIcons.store;
  }
}
