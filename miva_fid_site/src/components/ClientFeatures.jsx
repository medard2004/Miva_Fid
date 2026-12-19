import React from 'react';
import { 
  Smartphone, 
  Gift, 
  MapPin, 
  Sparkles, 
  Cake, 
  UserPlus, 
  QrCode, 
  CreditCard, 
  Check, 
  Wallet,
  Coins
} from 'lucide-react';

export default function ClientFeatures() {
  const clientPerks = [
    {
      icon: <Wallet size={24} className="text-primary" />,
      title: "Votre portefeuille digital tout-en-un",
      desc: "Ne perdez plus jamais vos cartes de fidélité au fond d'un tiroir ou d'un sac. Toutes vos enseignes préférées sont accessibles instantanément sur votre téléphone."
    },
    {
      icon: <Gift size={24} className="text-merchant" />,
      title: "Cadeaux et récompenses garantis",
      desc: "Cumulez les tampons et points à chaque passage. Dès que votre carte est remplie, profitez immédiatement de votre plat, soin ou produit offert en caisse."
    },
    {
      icon: <Cake size={24} className="text-warning" />,
      title: "Surprises le jour de votre anniversaire",
      desc: "Recevez automatiquement un cadeau ou une réduction spéciale de la part de vos commerçants favoris pour célébrer votre journée."
    },
    {
      icon: <Coins size={24} className="text-success" />,
      title: "Cagnotte Cashback en FCFA",
      desc: "Récupérez une partie de vos dépenses sous forme de cagnotte FCFA à réutiliser librement lors de vos prochains achats."
    },
    {
      icon: <UserPlus size={24} className="text-purple" />,
      title: "Parrainez vos proches et gagnez",
      desc: "Invitez vos amis et collègues à découvrir vos adresses préférées et débloquez des points et récompenses exclusifs supplémentaires."
    },
    {
      icon: <MapPin size={24} className="text-danger" />,
      title: "Découvrez les pépites de votre ville",
      desc: "Explorez la carte interactive de Lomé pour trouver les restaurants, salons, pressings et boutiques partenaires les plus proches de vous."
    }
  ];

  return (
    <section className="client-section" id="client">
      <div className="container">
        <div className="section-header text-center">
          <div className="badge badge-primary">
            <Smartphone size={14} />
            <span>Espace Consommateurs</span>
          </div>
          <h2 className="section-title">L'application qui récompense votre fidélité</h2>
          <p className="section-subtitle">
            Une expérience fluide, moderne et avantageuse pour tous vos achats du quotidien à Lomé.
          </p>
        </div>

        <div className="client-grid">
          {clientPerks.map((perk, index) => (
            <div key={index} className="client-card glass-panel">
              <div className="client-icon-wrapper">
                {perk.icon}
              </div>
              <h3 className="client-card-title">{perk.title}</h3>
              <p className="client-card-desc">{perk.desc}</p>
            </div>
          ))}
        </div>

        {/* Client App Interactive Preview Strip */}
        <div className="client-quote-banner glass-panel">
          <div className="quote-grid">
            <div className="quote-badge-item">
              <span className="big-stat">100%</span>
              <span className="stat-sub">Gratuit pour les clients</span>
            </div>
            <div className="quote-badge-item">
              <span className="big-stat">1 sec</span>
              <span className="stat-sub">Scan QR ultra-rapide</span>
            </div>
            <div className="quote-badge-item">
              <span className="big-stat">0 pub</span>
              <span className="stat-sub">Respect total de votre vie privée</span>
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
