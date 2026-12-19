import React from 'react';
import { Smartphone, Store, Apple, Play, Download, Sparkles, ShieldCheck, ArrowRight } from 'lucide-react';

export default function DownloadSection() {
  return (
    <section className="download-section" id="telecharger">
      <div className="container">
        <div className="download-box glass-panel">
          <div className="download-glow"></div>

          <div className="download-grid">
            {/* Left Info */}
            <div className="download-info">
              <div className="badge badge-primary">
                <Download size={14} />
                <span>Disponible Dès Maintenant</span>
              </div>
              <h2 className="download-title">
                Téléchargez <span className="gradient-text">Miva-Fid</span> sur votre mobile
              </h2>
              <p className="download-desc">
                Rejoignez la communauté de milliers de consommateurs et commerces à Lomé. Scannez, gagnez des récompenses et développez votre activité.
              </p>

              {/* Store Download Buttons */}
              <div className="store-buttons-row">
                <a href="#telecharger" className="store-btn">
                  <div className="store-icon">
                    <svg viewBox="0 0 24 24" width="24" height="24" fill="currentColor">
                      <path d="M3.609 1.814L13.792 12 3.61 22.186a2.22 2.22 0 0 1-.61-.399V2.213c.187-.145.397-.282.609-.399zm11.396 11.397l2.42 2.42-12.83 7.42 10.41-9.84zm0-2.422L4.595 2.949l12.83 7.42-2.42 2.42zm1.22 1.211l3.528-2.04a1.642 1.642 0 0 0 0-2.838l-3.528-2.04-1.898 1.898 1.898 5.02z"/>
                    </svg>
                  </div>
                  <div className="store-text">
                    <small>DISPONIBLE SUR</small>
                    <strong>Google Play</strong>
                  </div>
                </a>

                <a href="#telecharger" className="store-btn">
                  <div className="store-icon">
                    <svg viewBox="0 0 24 24" width="24" height="24" fill="currentColor">
                      <path d="M18.71 19.5c-.83 1.24-1.71 2.45-3.05 2.47-1.34.03-1.77-.79-3.29-.79-1.53 0-2 .77-3.27.82-1.31.05-2.3-1.32-3.14-2.53C4.25 17 2.94 12.45 4.7 9.39c.87-1.52 2.43-2.48 4.12-2.51 1.28-.02 2.5.87 3.29.87.78 0 2.26-1.07 3.81-.91.65.03 2.47.26 3.64 1.98-.09.06-2.17 1.28-2.15 3.81.03 3.02 2.65 4.03 2.68 4.04-.03.07-.42 1.44-1.38 2.83M15.97 6.36c.63-.78 1.06-1.87.94-2.96-.92.04-2.04.62-2.7 1.39-.58.68-1.09 1.77-.95 2.84 1.03.08 2.08-.49 2.71-1.27z"/>
                    </svg>
                  </div>
                  <div className="store-text">
                    <small>TÉLÉCHARGER SUR</small>
                    <strong>App Store</strong>
                  </div>
                </a>
              </div>

              {/* Direct APK Link */}
              <div className="apk-link-wrapper">
                <a href="#telecharger" className="apk-link">
                  <Download size={14} />
                  <span>Téléchargement direct APK Android (Version 1.0.4)</span>
                </a>
              </div>

              <div className="download-trust-features">
                <div className="trust-pill">
                  <ShieldCheck size={16} color="var(--success)" />
                  <span>Données 100% sécurisées</span>
                </div>
                <div className="trust-pill">
                  <Sparkles size={16} color="var(--primary-light)" />
                  <span>Mises à jour gratuites régulières</span>
                </div>
              </div>
            </div>

            {/* Right Mini Card Preview */}
            <div className="download-mockup-col">
              <div className="download-card-visual">
                <div className="download-badge-floating">
                  <Store size={18} color="var(--merchant-light)" />
                  <div>
                    <strong>Espace Pro & Client</strong>
                    <small>Une seule app pour tous les usages</small>
                  </div>
                </div>

                <div className="qr-scan-preview-box glass-panel">
                  <div className="qr-box-inner">
                    <img 
                      src="/logo_mivaFid_icon.png" 
                      alt="Miva-Fid" 
                      className="qr-center-logo"
                      onError={(e) => { e.target.style.display = 'none'; }}
                    />
                    <div className="qr-simulated-pattern">
                      <div className="qr-corner top-left"></div>
                      <div className="qr-corner top-right"></div>
                      <div className="qr-corner bottom-left"></div>
                      <div className="qr-laser-line"></div>
                    </div>
                  </div>
                  <span className="qr-desc-text">Scannez pour installer l'application</span>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
