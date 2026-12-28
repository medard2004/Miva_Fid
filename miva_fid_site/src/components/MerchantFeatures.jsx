import React from 'react';
import { 
  Store, 
  MessageSquare, 
  Users, 
  BarChart3, 
  ShieldAlert, 
  Smartphone, 
  Sparkles, 
  Check, 
  ArrowRight,
  Send,
  Layers,
  Percent
} from 'lucide-react';

export default function MerchantFeatures() {
  const merchantPillars = [
    {
      icon: <MessageSquare size={24} className="text-primary" />,
      tag: "Marketing Direct",
      title: "Campagnes SMS ciblées à fort impact",
      desc: "Envoyez des promotions ciblées à vos clients selon leurs habitudes : inactifs depuis 30 jours, anniversaires, ou proches d'une récompense. Taux d'ouverture garanti à 98% à Lomé.",
      highlight: "Segmentations intelligentes en 1 clic"
    },
    {
      icon: <Layers size={24} className="text-merchant" />,
      tag: "Programmes Flexibles",
      title: "Tampons, Points ou Cashback en FCFA",
      desc: "Personnalisez votre système de fidélité sur-mesure : 10 passages = 1 cadeau, points par palier de dépense, ou pourcentage reversé en cagnotte FCFA.",
      highlight: "Règles 100% configurables"
    },
    {
      icon: <BarChart3 size={24} className="text-success" />,
      tag: "Statistiques & KPIs",
      title: "Tableau de bord de rétention en temps réel",
      desc: "Visualisez le nombre de clients fidélisés, le panier moyen, les heures de pointe, et mesurez précisément l'augmentation de votre chiffre d'affaires mensuel.",
      highlight: "Données claires et exportables"
    },
    {
      icon: <Users size={24} className="text-warning" />,
      tag: "Gestion d'Équipe",
      title: "Multi-caisses et accès serveurs sécurisés",
      desc: "Attribuez des accès caissiers/serveurs pour le scan rapide sans divulguer vos statistiques confidentielles ni vos réglages de gestion.",
      highlight: "Comptes collaborateurs illimités"
    },
    {
      icon: <Store size={24} className="text-purple" />,
      tag: "Vitrine Digitale",
      title: "Votre commerce géolocalisé et visible",
      desc: "Présentez vos horaires d'ouverture, coordonnées, liens WhatsApp, Instagram, TikTok et avis clients vérifiés au sein de l'annuaire Miva-Fid.",
      highlight: "Attirez de nouveaux clients du quartier"
    },
    {
      icon: <ShieldAlert size={24} className="text-danger" />,
      tag: "Sécurité Maximale",
      title: "Protection anti-fraude intelligente",
      desc: "QR codes dynamiques à usage unique, restrictions par créneau horaire et alertes automatiques pour bloquer tout abus ou double-tamponnage.",
      highlight: "Fiabilité et sérénité garanties"
    }
  ];

  return (
    <section className="features-section" id="commercant">
      <div className="container">
        <div className="section-header text-center">
          <div className="badge badge-merchant">
            <Store size={14} />
            <span>Espace Commerçants & Pros</span>
          </div>
          <h2 className="section-title">Tout pour faire revenir vos clients, sans effort</h2>
          <p className="section-subtitle">
            Une suite d'outils digitaux conçue pour booster la fréquentation et le panier moyen de votre établissement.
          </p>
        </div>

        <div className="features-grid">
          {merchantPillars.map((item, idx) => (
            <div key={idx} className="feature-card glass-panel">
              <div className="feature-card-header">
                <div className="feature-icon-box">
                  {item.icon}
                </div>
                <span className="feature-tag">{item.tag}</span>
              </div>
              <h3 className="feature-title">{item.title}</h3>
              <p className="feature-desc">{item.desc}</p>
              <div className="feature-highlight">
                <Check size={14} color="var(--success)" />
                <span>{item.highlight}</span>
              </div>
            </div>
          ))}
        </div>

        {/* Merchant SMS Campaign Highlight Banner */}
        <div className="merchant-banner glass-panel">
          <div className="banner-content">
            <div className="badge badge-primary">
              <Sparkles size={14} />
              <span>Nouveau sur Miva-Fid</span>
            </div>
            <h3>Relancez vos clients inactifs en 30 secondes chrono</h3>
            <p>
              Un mercredi calme ? Lancez un SMS flash : <em>"Revenez ce midi et profitez d'une boisson offerte chez Le Délice !"</em>. Remplissez vos tables instantanément.
            </p>
            <div className="banner-cta">
              <a href="#simulateur" className="btn btn-primary">
                <Send size={16} />
                Découvrir la puissance des campagnes
              </a>
            </div>
          </div>
          <div className="banner-graphic">
            <div className="sms-bubble-mockup">
              <div className="sms-header">
                <span className="sms-sender">MivaFid • Restaurant Le Délice</span>
                <span className="sms-time">11:45</span>
              </div>
              <p className="sms-body">
                "Bonjour Marc ! Vous nous manquez. Venez déjeuner ce midi et bénéficiez de <strong>-15%</strong> sur votre addition avec votre carte fidélité !"
              </p>
              <div className="sms-footer">
                <span className="sms-badge">Taux de retour : 34%</span>
              </div>
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
