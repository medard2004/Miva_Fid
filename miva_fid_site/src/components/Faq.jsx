import React, { useState } from 'react';
import { HelpCircle, ChevronDown, Sparkles } from 'lucide-react';

export default function Faq() {
  const [openIdx, setOpenIdx] = useState(0);

  const faqs = [
    {
      q: "Ai-je besoin d'acheter un terminal ou du matériel spécifique ?",
      a: "Non, absolument aucun ! Miva-Fid fonctionne directement sur vos smartphones existants (Android et iPhone) ou sur votre tablette en caisse. Vous n'avez aucun équipement coûteux à investir."
    },
    {
      q: "L'application fonctionne-t-elle sans connexion Internet constante ?",
      a: "Oui ! Miva-Fid intègre un mode hors-ligne intelligent. Vous pouvez continuer à scanner les cartes de vos clients même en cas de coupure de réseau ; toutes les données se synchronisent automatiquement dès que la connexion revient."
    },
    {
      q: "Comment mes clients obtiennent-ils leur carte de fidélité ?",
      a: "C'est instantané : le client télécharge l'application Miva-Fid et scanne le QR code posé sur votre comptoir ou présente son QR client. S'il n'a pas encore l'appli, vous pouvez aussi le retrouver par son simple numéro de téléphone."
    },
    {
      q: "Comment fonctionnent les campagnes de SMS marketing ?",
      a: "Depuis votre espace commerçant, vous choisissez votre cible (ex: tous vos clients, ou ceux qui ne sont pas venus depuis 30 jours, ou ceux qui ont leur anniversaire cette semaine). Vous tapez votre message et l'envoi est instantané avec le nom de votre établissement."
    },
    {
      q: "Mes collaborateurs et serveurs peuvent-ils scanner sans voir mes chiffres ?",
      a: "Oui, vous pouvez créer des profils 'Caissier / Équipe' avec des accès restreints. Ils peuvent scanner et tamponner les cartes des clients mais n'ont pas accès à vos statistiques financières ni à vos réglages avancés."
    },
    {
      q: "Combien de temps prend la mise en place dans mon commerce ?",
      a: "Moins de 5 minutes ! Notre équipe à Lomé peut également vous accompagner gratuitement pour installer votre chevalet QR sur votre comptoir et former vos équipes."
    }
  ];

  const toggleFaq = (idx) => {
    setOpenIdx(openIdx === idx ? -1 : idx);
  };

  return (
    <section className="faq-section" id="faq">
      <div className="container">
        <div className="section-header text-center">
          <div className="badge badge-primary">
            <HelpCircle size={14} />
            <span>Questions Fréquentes</span>
          </div>
          <h2 className="section-title">Tout ce que vous devez savoir</h2>
          <p className="section-subtitle">
            Vous avez des questions ? Nous avons les réponses pour vous lancer sereinement.
          </p>
        </div>

        <div className="faq-accordion-wrapper">
          {faqs.map((faq, idx) => {
            const isOpen = openIdx === idx;
            return (
              <div 
                key={idx} 
                className={`faq-item glass-panel ${isOpen ? 'open' : ''}`}
                onClick={() => toggleFaq(idx)}
              >
                <div className="faq-question">
                  <span className="faq-q-text">{faq.q}</span>
                  <div className={`faq-chevron ${isOpen ? 'rotated' : ''}`}>
                    <ChevronDown size={20} />
                  </div>
                </div>
                {isOpen && (
                  <div className="faq-answer fade-in">
                    <p>{faq.a}</p>
                  </div>
                )}
              </div>
            );
          })}
        </div>
      </div>
    </section>
  );
}
