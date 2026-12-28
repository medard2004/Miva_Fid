import React from 'react';
import { Heart, MessageCircle, Mail, MapPin, Phone, Instagram, Facebook, ArrowUp } from 'lucide-react';

export default function Footer() {
  const scrollToTop = () => {
    window.scrollTo({ top: 0, behavior: 'smooth' });
  };

  return (
    <footer className="footer-wrapper">
      <div className="container">
        <div className="footer-grid">
          {/* Brand Info */}
          <div className="footer-col footer-brand-col">
            <div className="footer-logo">
              <img 
                src="/logo_mivaFid_icon.png" 
                alt="Miva-Fid" 
                className="brand-icon"
                onError={(e) => { e.target.style.display = 'none'; }}
              />
              <span className="brand-title">Miva<span className="brand-accent">Fid</span></span>
            </div>
            <p className="footer-desc">
              La plateforme de fidélisation digitale nouvelle génération pour les commerces locaux, restaurants et boutiques à Lomé et en Afrique de l'Ouest.
            </p>
            <div className="footer-socials">
              <a href="https://wa.me/22890000000" target="_blank" rel="noopener noreferrer" className="social-btn" title="WhatsApp">
                <MessageCircle size={18} />
              </a>
              <a href="#" className="social-btn" title="Instagram">
                <Instagram size={18} />
              </a>
              <a href="#" className="social-btn" title="Facebook">
                <Facebook size={18} />
              </a>
            </div>
          </div>

          {/* Quick Links: Commerçants */}
          <div className="footer-col">
            <h4 className="footer-heading">Pour les Commerçants</h4>
            <ul className="footer-links">
              <li><a href="#commercant">Programme à Tampons</a></li>
              <li><a href="#commercant">Campagnes SMS Ciblées</a></li>
              <li><a href="#commercant">Vitrine & Avis Clients</a></li>
              <li><a href="#calculateur">Calculateur de Rentabilité</a></li>
              <li><a href="#commercant">Support & Formation Lomé</a></li>
            </ul>
          </div>

          {/* Quick Links: Clients */}
          <div className="footer-col">
            <h4 className="footer-heading">Pour les Clients</h4>
            <ul className="footer-links">
              <li><a href="#client">Portefeuille Fidélité</a></li>
              <li><a href="#client">Récompenses & Cadeaux</a></li>
              <li><a href="#client">Bonus Anniversaire</a></li>
              <li><a href="#simulateur">Simulateur de Scan</a></li>
              <li><a href="#telecharger">Télécharger l'App</a></li>
            </ul>
          </div>

          {/* Contact & Location */}
          <div className="footer-col">
            <h4 className="footer-heading">Contact & Localisation</h4>
            <ul className="footer-contact-list">
              <li>
                <MapPin size={16} className="contact-icon" />
                <span>Lomé, Togo 🇹🇬</span>
              </li>
              <li>
                <Phone size={16} className="contact-icon" />
                <span>+228 90 00 00 00</span>
              </li>
              <li>
                <Mail size={16} className="contact-icon" />
                <span>contact@mivafid.com</span>
              </li>
            </ul>
          </div>
        </div>

        {/* Bottom Bar */}
        <div className="footer-bottom">
          <p className="footer-copy">
            © {new Date().getFullYear()} Miva-Fid. Fait avec passion à Lomé 🇹🇬. Tous droits réservés.
          </p>

          <button onClick={scrollToTop} className="scroll-top-btn" title="Retour en haut">
            <ArrowUp size={16} />
            Haut de page
          </button>
        </div>
      </div>
    </footer>
  );
}
