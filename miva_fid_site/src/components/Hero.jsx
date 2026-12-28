import React from 'react';
import { Sparkles, ArrowRight, Store, QrCode, ShieldCheck, CheckCircle2, Gift, Zap, ChevronRight } from 'lucide-react';

export default function Hero({ onOpenDemo }) {
  return (
    <section className="hero-section">
      <div className="container hero-grid">
        {/* Left Column: Copywriting & CTAs */}
        <div className="hero-content">
          <div className="badge badge-primary hero-badge fade-in">
            <Sparkles size={14} />
            <span>La 1ère plateforme de fidélité digitale à Lomé</span>
          </div>

          <h1 className="hero-title">
            Dites adieu aux cartes papier.<br />
            <span className="gradient-text">Fidélisez vos clients</span> en un clin d'œil.
          </h1>

          <p className="hero-subtitle">
            <strong>Miva-Fid</strong> réunit commerçants locaux et consommateurs sur une application mobile ultra-rapide. 
            Tamponnage QR instantané, récompenses exclusives, campagnes SMS ciblées et suivi d'activité en temps réel en FCFA.
          </p>

          {/* Quick Value Pillars */}
          <div className="hero-pillars">
            <div className="pillar-item">
              <CheckCircle2 size={18} className="pillar-icon" />
              <span>100% sans carte papier</span>
            </div>
            <div className="pillar-item">
              <CheckCircle2 size={18} className="pillar-icon" />
              <span>Scan QR en moins d'1 sec</span>
            </div>
            <div className="pillar-item">
              <CheckCircle2 size={18} className="pillar-icon" />
              <span>Fonctionne même hors-ligne</span>
            </div>
          </div>

          {/* Action CTAs */}
          <div className="hero-cta-group">
            <a href="#commercant" className="btn btn-merchant btn-lg">
              <Store size={20} />
              Rejoindre comme Commerçant
              <ChevronRight size={18} />
            </a>

            <button onClick={onOpenDemo} className="btn btn-secondary btn-lg">
              <Sparkles size={20} color="var(--primary-light)" />
              Tester le Simulateur
            </button>
          </div>

          {/* Trust snippet */}
          <div className="hero-trust">
            <div className="avatar-stack">
              <div className="avatar-circle">🍔</div>
              <div className="avatar-circle">☕</div>
              <div className="avatar-circle">👗</div>
              <div className="avatar-circle">✂️</div>
            </div>
            <div className="trust-text">
              <div className="stars">★★★★★</div>
              <span>Adopté par les restaurants, salons et boutiques de Lomé</span>
            </div>
          </div>
        </div>

        {/* Right Column: Interactive Phone Mockup */}
        <div className="hero-visual">
          <div className="phone-wrapper">
            {/* Ambient Background Glow */}
            <div className="phone-glow"></div>
            
            {/* Phone Bezel */}
            <div className="phone-mockup">
              <div className="phone-notch">
                <div className="phone-camera"></div>
                <div className="phone-speaker"></div>
              </div>

              {/* Phone Screen Content */}
              <div className="phone-screen">
                {/* App Screen Header */}
                <div className="app-header">
                  <div className="app-user-info">
                    <span className="app-greeting">Bonjour Koffi 👋</span>
                    <span className="app-sub-status">Membre VIP Or</span>
                  </div>
                  <div className="app-header-qr">
                    <QrCode size={20} color="#FFFFFF" />
                  </div>
                </div>

                {/* Main Loyalty Card */}
                <div className="app-loyalty-card">
                  <div className="card-top">
                    <div>
                      <span className="shop-type">RESTAURANT & LOUNGE</span>
                      <h4 className="shop-title">Le Délice de Lomé</h4>
                    </div>
                    <span className="card-badge-vip">8 / 10 TAMPONS</span>
                  </div>

                  <div className="stamps-grid-mini">
                    {[1, 2, 3, 4, 5, 6, 7, 8].map((i) => (
                      <div key={i} className="stamp-slot-mini filled">
                        <Gift size={12} />
                      </div>
                    ))}
                    {[9, 10].map((i) => (
                      <div key={i} className="stamp-slot-mini empty">
                        <span>{i}</span>
                      </div>
                    ))}
                  </div>

                  <div className="card-bottom">
                    <div className="card-perk">
                      <Zap size={13} color="#FBBF24" />
                      <span>Prochain palier : 1 Plat offert !</span>
                    </div>
                    <span className="card-expiry mono">Valable 2026</span>
                  </div>
                </div>

                {/* Floating Notification Item */}
                <div className="floating-notif-card glass-panel fade-in">
                  <div className="notif-icon-box">
                    <Sparkles size={16} color="#10B981" />
                  </div>
                  <div className="notif-text">
                    <strong>+1 Tampon validé !</strong>
                    <span>Au comptoir • Il y a 2 min</span>
                  </div>
                </div>

                {/* Quick Action Bar inside App Mockup */}
                <div className="app-dock">
                  <div className="dock-item active">Mes Cartes</div>
                  <div className="dock-item">Scanner</div>
                  <div className="dock-item">Cadeaux</div>
                </div>
              </div>
            </div>

            {/* Floating feature pills around phone */}
            <div className="floating-badge badge-top-left glass-panel">
              <ShieldCheck size={18} color="#10B981" />
              <div>
                <strong>Sécurisé & Anti-Fraude</strong>
                <small>QR codes dynamiques cryptés</small>
              </div>
            </div>

            <div className="floating-badge badge-bottom-right glass-panel">
              <Zap size={18} color="#F59E0B" />
              <div>
                <strong>+40% de Rétention</strong>
                <small>Vos clients reviennent plus souvent</small>
              </div>
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
