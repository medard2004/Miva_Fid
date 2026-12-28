import React from 'react';
import { TrendingUp, Smartphone, Clock, Award } from 'lucide-react';

export default function Stats() {
  const statsData = [
    {
      icon: <TrendingUp className="stat-icon text-primary" size={28} />,
      value: "+40%",
      label: "Fidélisation Client",
      description: "Augmentation moyenne de la fréquence de visite chez nos commerçants partenaires."
    },
    {
      icon: <Clock className="stat-icon text-success" size={28} />,
      value: "< 2 sec",
      label: "Validation en Caisse",
      description: "Scan QR instantané et sans attente, même lors des pics de forte affluence."
    },
    {
      icon: <Smartphone className="stat-icon text-purple" size={28} />,
      value: "0 FCFA",
      label: "Matériel Requis",
      description: "Aucun terminal coûteux à acheter. Tout fonctionne sur vos téléphones existants."
    },
    {
      icon: <Award className="stat-icon text-warning" size={28} />,
      value: "100%",
      label: "Zéro Papier Perdu",
      description: "Vos clients ont toujours leurs cartes sur eux dans l'application Miva-Fid."
    }
  ];

  return (
    <section className="stats-section" id="solutions">
      <div className="container">
        <div className="stats-header text-center">
          <h2 className="section-title">Pourquoi les commerces passent à la vitesse supérieure</h2>
          <p className="section-subtitle">
            Une technologie pensée pour les réalités du commerce local togolais et ouest-africain.
          </p>
        </div>

        <div className="stats-grid">
          {statsData.map((item, idx) => (
            <div key={idx} className="stat-card glass-panel">
              <div className="stat-icon-wrapper">
                {item.icon}
              </div>
              <div className="stat-value mono">{item.value}</div>
              <div className="stat-label">{item.label}</div>
              <p className="stat-desc">{item.description}</p>
            </div>
          ))}
        </div>
      </div>
    </section>
  );
}
