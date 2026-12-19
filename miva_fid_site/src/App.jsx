import React, { useState, useEffect } from 'react';
import Navbar from './components/Navbar';
import Hero from './components/Hero';
import Stats from './components/Stats';
import InteractiveSimulator from './components/InteractiveSimulator';
import MerchantFeatures from './components/MerchantFeatures';
import ClientFeatures from './components/ClientFeatures';
import RoiCalculator from './components/RoiCalculator';
import HowItWorks from './components/HowItWorks';
import Testimonials from './components/Testimonials';
import Faq from './components/Faq';
import DownloadSection from './components/DownloadSection';
import Footer from './components/Footer';

export default function App() {
  const [isDark, setIsDark] = useState(() => {
    const saved = localStorage.getItem('miva_theme');
    return saved ? saved === 'dark' : true;
  });

  useEffect(() => {
    if (isDark) {
      document.documentElement.classList.remove('light');
      document.documentElement.classList.add('dark');
      localStorage.setItem('miva_theme', 'dark');
    } else {
      document.documentElement.classList.remove('dark');
      document.documentElement.classList.add('light');
      localStorage.setItem('miva_theme', 'light');
    }
  }, [isDark]);

  const toggleTheme = () => {
    setIsDark(prev => !prev);
  };

  const handleOpenDemo = () => {
    const simulatorEl = document.getElementById('simulateur');
    if (simulatorEl) {
      simulatorEl.scrollIntoView({ behavior: 'smooth' });
    }
  };

  return (
    <div className="app-root">
      {/* Background Animated Glowing Orbs */}
      <div className="bg-mesh" aria-hidden="true">
        <div className="orb orb-1"></div>
        <div className="orb orb-2"></div>
        <div className="orb orb-3"></div>
      </div>

      {/* Main Navigation Bar */}
      <Navbar isDark={isDark} toggleTheme={toggleTheme} onOpenDemo={handleOpenDemo} />

      {/* Page Sections */}
      <main>
        <Hero onOpenDemo={handleOpenDemo} />
        <Stats />
        <InteractiveSimulator />
        <MerchantFeatures />
        <ClientFeatures />
        <RoiCalculator />
        <HowItWorks />
        <Testimonials />
        <Faq />
        <DownloadSection />
      </main>

      {/* Footer */}
      <Footer />
    </div>
  );
}
