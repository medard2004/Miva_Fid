import React, { useState } from 'react';
import { Smartphone, QrCode, Gift, ArrowRight, Store, UserCheck, Sparkles } from 'lucide-react';

export default function HowItWorks() {
  const [activeTab, setActiveTab] = useState('commercant'); // 'commercant' | 'client'

  const merchantSteps = [
    {
      step: "01",
      title: "Créez votre compte en 2 minutes",
      desc: "Définissez les règles de votre programme : 10 tampons pour un cadeau, des points ou du cashback en FCFA. Votre QR Code de caisse est généré instantanément.",
      badge: "Configuration express"
    },
    {
      step: "02",
      title: "Scannez lors du passage en caisse",
      desc: "À chaque achat, scannez le QR code sur l'écran du client en moins d'une seconde depuis votre propre smartphone. Zéro matériel additionnel.",
      badge: "Scan instantané"
    },
    {
      step: "03",
      title: "Développez votre communauté",
      desc: "Analysez vos statistiques, envoyez des campagnes SMS ciblées pour relancer les clients inactifs et observez vos ventes décoller.",
      badge: "Rétention maximale"
    }
  ];

  const clientSteps = [
    {
      step: "01",
      title: "Téléchargez l'application",
      desc: "Installez Miva-Fid gratuitement sur Google Play ou l'App Store. Aucun compte complexe requis, votre profil est actif en quelques secondes.",
      badge: "100% Gratuit"
    },
    {
      step: "02",
      title: "Présentez votre QR Code",
      desc: "Lors de vos passages chez vos commerçants, restaurants et salons partenaires à Lomé, montrez simplement votre QR Code sur votre smartphone.",
      badge: "Sans carte plastique"
    },
    {
      step: "03",
      title: "Profitez de vos récompenses",
      desc: "Dès votre carte remplie, débloquez des repas offerts, réductions exclusives, cadeaux d'anniversaire et cashback en FCFA.",
      badge: "Cadeaux garantis"
    }
  ];

  const currentSteps = activeTab === 'commercant' ? merchantSteps : clientSteps;

  return (
    <section className="how-it-works-section" id="fonctionnalites">
      <div className="container">
        <div className="section-header text-center">
          <div className="badge badge-primary">
            <Sparkles size={14} />
            <span>Simplicité Absolue</span>
          </div>
          <h2 className="section-title">Comment fonctionne Miva-Fid ?</h2>
          <p className="section-subtitle">
            Une prise en main immédiate, conçue pour être intuitive dès la première seconde.
          </p>

          {/* Toggle Switcher */}
          <div className="toggle-tab-group">
            <button 
              className={`toggle-tab-btn ${activeTab === 'commercant' ? 'active' : ''}`}
              onClick={() => setActiveTab('commercant')}
            >
              <Store size={18} />
              Côté Commerçant
            </button>
            <button 
              className={`toggle-tab-btn ${activeTab === 'client' ? 'active' : ''}`}
              onClick={() => setActiveTab('client')}
            >
              <Smartphone size={18} />
              Côté Client
            </button>
          </div>
        </div>

        <div className="steps-grid">
          {currentSteps.map((s, index) => (
            <div key={index} className="step-card glass-panel fade-in">
              <div className="step-number-badge mono">{s.step}</div>
              <div className="step-tag">{s.badge}</div>
              <h3 className="step-title">{s.title}</h3>
              <p className="step-desc">{s.desc}</p>
            </div>
          ))}
        </div>
      </div>
    </section>
  );
}
