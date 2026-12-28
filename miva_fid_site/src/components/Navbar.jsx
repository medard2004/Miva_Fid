import React, { useState, useEffect } from 'react';
import { Sun, Moon, Smartphone, Store, Menu, X, ArrowRight, Sparkles } from 'lucide-react';

export default function Navbar({ isDark, toggleTheme, onOpenDemo }) {
  const [scrolled, setScrolled] = useState(false);
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);

  useEffect(() => {
    const handleScroll = () => {
      setScrolled(window.scrollY > 20);
    };
    window.addEventListener('scroll', handleScroll);
    return () => window.removeEventListener('scroll', handleScroll);
  }, []);

  return (
    <header className={`navbar-wrapper ${scrolled ? 'navbar-scrolled' : ''}`}>
      <div className="container nav-content">
        {/* Brand Logo */}
        <a href="#" className="nav-brand">
          <div className="logo-box">
            <img 
              src="/logo_mivaFid_icon.png" 
              alt="Miva-Fid Logo" 
              className="brand-icon"
              onError={(e) => {
                e.target.style.display = 'none';
              }} 
            />
            <div className="logo-glow"></div>
          </div>
          <div className="brand-text-wrapper">
            <span className="brand-title">Miva<span className="brand-accent">Fid</span></span>
            <span className="brand-badge">Lomé 🇹🇬</span>
          </div>
        </a>

        {/* Desktop Navigation Links */}
        <nav className="nav-links desktop-only">
          <a href="#solutions" className="nav-link">Solutions</a>
          <a href="#simulateur" className="nav-link" onClick={onOpenDemo}>
            <Sparkles size={14} className="nav-link-icon" />
            Simulateur Live
          </a>
          <a href="#commercant" className="nav-link">Pour Commerçants</a>
          <a href="#client" className="nav-link">Pour Clients</a>
          <a href="#fonctionnalites" className="nav-link">Fonctionnalités</a>
          <a href="#faq" className="nav-link">FAQ</a>
        </nav>

        {/* Action Controls */}
        <div className="nav-actions">
          {/* Theme Switcher */}
          <button 
            className="theme-toggle-btn"
            onClick={toggleTheme}
            aria-label="Changer de thème"
            title={isDark ? "Passer en mode clair" : "Passer en mode sombre"}
          >
            {isDark ? <Sun size={18} className="theme-icon sun" /> : <Moon size={18} className="theme-icon moon" />}
          </button>

          {/* CTAs */}
          <a href="#commercant" className="btn btn-secondary btn-sm desktop-only">
            <Store size={15} />
            Espace Pro
          </a>

          <a href="#telecharger" className="btn btn-primary btn-sm desktop-only">
            <Smartphone size={15} />
            Télécharger
          </a>

          {/* Mobile Menu Toggle */}
          <button 
            className="mobile-menu-btn"
            onClick={() => setMobileMenuOpen(!mobileMenuOpen)}
            aria-label="Menu mobile"
          >
            {mobileMenuOpen ? <X size={24} /> : <Menu size={24} />}
          </button>
        </div>
      </div>

      {/* Mobile Menu Dropdown */}
      {mobileMenuOpen && (
        <div className="mobile-menu-drawer glass-panel fade-in">
          <a href="#solutions" className="mobile-nav-link" onClick={() => setMobileMenuOpen(false)}>Solutions</a>
          <a href="#simulateur" className="mobile-nav-link" onClick={() => { setMobileMenuOpen(false); if(onOpenDemo) onOpenDemo(); }}>
            <Sparkles size={16} color="var(--primary-light)" />
            Simulateur Interactif
          </a>
          <a href="#commercant" className="mobile-nav-link" onClick={() => setMobileMenuOpen(false)}>Espace Commerçant</a>
          <a href="#client" className="mobile-nav-link" onClick={() => setMobileMenuOpen(false)}>Espace Client</a>
          <a href="#fonctionnalites" className="mobile-nav-link" onClick={() => setMobileMenuOpen(false)}>Fonctionnalités</a>
          <a href="#faq" className="mobile-nav-link" onClick={() => setMobileMenuOpen(false)}>FAQ</a>
          
          <div className="mobile-menu-cta">
            <a href="#telecharger" className="btn btn-primary w-full" onClick={() => setMobileMenuOpen(false)}>
              <Smartphone size={18} />
              Installer l'application
            </a>
            <a href="#commercant" className="btn btn-merchant w-full" onClick={() => setMobileMenuOpen(false)}>
              <Store size={18} />
              Digitaliser mon commerce
            </a>
          </div>
        </div>
      )}
    </header>
  );
}
