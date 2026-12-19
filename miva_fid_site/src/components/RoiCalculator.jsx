import React, { useState } from 'react';
import { Calculator, TrendingUp, Sparkles, ArrowRight, DollarSign, Store } from 'lucide-react';

export default function RoiCalculator() {
  const [dailyClients, setDailyClients] = useState(45);
  const [averageBasket, setAverageBasket] = useState(4000); // 4000 FCFA

  // Formula:
  // With 25% retention boost and 1.35x visit frequency on the loyal client segment (estimated 30% of base)
  // Additional monthly revenue = dailyClients * 30 days * 30% loyal * 25% extra visits * averageBasket
  const loyalBase = Math.round(dailyClients * 0.35);
  const extraMonthlyVisits = Math.round(loyalBase * 30 * 0.25);
  const extraMonthlyRevenue = extraMonthlyVisits * averageBasket;
  const annualGain = extraMonthlyRevenue * 12;

  const formatFcfa = (amount) => {
    return new Intl.NumberFormat('fr-FR').format(amount) + ' FCFA';
  };

  return (
    <section className="roi-section" id="calculateur">
      <div className="container">
        <div className="roi-wrapper glass-panel">
          <div className="roi-header">
            <div className="badge badge-primary">
              <Calculator size={14} />
              <span>Simulateur de Croissance</span>
            </div>
            <h2 className="section-title">Estimez votre gain de chiffre d'affaires</h2>
            <p className="section-subtitle">
              Calculé sur la base d'une augmentation moyenne de 25% de la fréquence de retour de vos clients fidélisés.
            </p>
          </div>

          <div className="roi-grid">
            {/* Input Sliders */}
            <div className="roi-inputs">
              <div className="slider-group">
                <div className="slider-label-row">
                  <span className="slider-title">Clients accueillis par jour</span>
                  <span className="slider-val mono">{dailyClients} clients</span>
                </div>
                <input 
                  type="range" 
                  min="10" 
                  max="300" 
                  step="5"
                  value={dailyClients}
                  onChange={(e) => setDailyClients(Number(e.target.value))}
                  className="custom-range"
                />
                <div className="range-bounds">
                  <span>10/j</span>
                  <span>150/j</span>
                  <span>300+/j</span>
                </div>
              </div>

              <div className="slider-group">
                <div className="slider-label-row">
                  <span className="slider-title">Panier moyen par passage</span>
                  <span className="slider-val mono">{formatFcfa(averageBasket)}</span>
                </div>
                <input 
                  type="range" 
                  min="500" 
                  max="30000" 
                  step="500"
                  value={averageBasket}
                  onChange={(e) => setAverageBasket(Number(e.target.value))}
                  className="custom-range range-merchant"
                />
                <div className="range-bounds">
                  <span>500 FCFA</span>
                  <span>15 000 FCFA</span>
                  <span>30 000+ FCFA</span>
                </div>
              </div>

              <div className="roi-assumptions">
                <small>
                  💡 <em>Fidéliser un client existant coûte 5 à 7 fois moins cher que d'en acquérir un nouveau.</em>
                </small>
              </div>
            </div>

            {/* Calculated Output Box */}
            <div className="roi-output-card">
              <div className="roi-badge-estimate">
                <TrendingUp size={16} />
                <span>Gain Estimé avec Miva-Fid</span>
              </div>

              <div className="revenue-gain-highlight">
                <span className="gain-label">Revenu additionnel mensuel estimé :</span>
                <div className="gain-value gradient-text-merchant mono">
                  +{formatFcfa(extraMonthlyRevenue)}
                </div>
                <span className="gain-annual mono">
                  soit env. <strong>+{formatFcfa(annualGain)}</strong> par an
                </span>
              </div>

              <div className="roi-stats-mini">
                <div className="mini-stat-col">
                  <strong>+{extraMonthlyVisits}</strong>
                  <span>visites client / mois</span>
                </div>
                <div className="mini-stat-col">
                  <strong>+35%</strong>
                  <span>taux d'engagement</span>
                </div>
              </div>

              <a href="#commercant" className="btn btn-primary w-full">
                <Store size={18} />
                Lancer mon programme de fidélité
              </a>
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
