import React from 'react';
import { Star, Quote, CheckCircle2, Store } from 'lucide-react';

export default function Testimonials() {
  const reviews = [
    {
      name: "Edoh Mensah",
      role: "Gérant",
      business: "Restaurant Le Délice (Tokoin)",
      avatar: "👨🏾‍🍳",
      rating: 5,
      quote: "Avant Miva-Fid, nous distribuions des cartes en carton que les clients oubliaient toujours à la maison. Depuis qu'on est passés au QR code digital, nos clients réguliers reviennent deux fois plus souvent pour débloquer leur plat offert !"
    },
    {
      name: "Abla Lawson",
      role: "Fondatrice",
      business: "Salon Glamour & Spa (Hedzranawoe)",
      avatar: "💇🏾‍♀️",
      rating: 5,
      quote: "La fonctionnalité de SMS pour relancer les clientes inactives depuis 1 mois est magique. En un seul envoi le jeudi soir, mon salon est complet tout le week-end. C'est l'investissement le plus rentable de mon activité."
    },
    {
      name: "Koffi Amegadje",
      role: "Directeur",
      business: "Boutique Afrik Fashion (Agoè)",
      avatar: "👔",
      rating: 5,
      quote: "Le scan est ultra rapide lors du passage en caisse, mes vendeurs l'ont adopté en 5 minutes chrono sur leurs téléphones. Zéro bug, application fluide et une assistance toujours disponible à Lomé."
    }
  ];

  return (
    <section className="testimonials-section">
      <div className="container">
        <div className="section-header text-center">
          <div className="badge badge-success">
            <Star size={14} />
            <span>Retours d'Expérience</span>
          </div>
          <h2 className="section-title">Adopté par les commerçants de Lomé</h2>
          <p className="section-subtitle">
            Découvrez comment Miva-Fid transforme la relation client au quotidien dans nos quartiers.
          </p>
        </div>

        <div className="testimonials-grid">
          {reviews.map((r, i) => (
            <div key={i} className="testimonial-card glass-panel">
              <div className="card-top-quote">
                <Quote size={28} className="quote-icon" />
                <div className="stars-row">
                  {Array.from({ length: r.rating }).map((_, idx) => (
                    <Star key={idx} size={15} fill="#F59E0B" color="#F59E0B" />
                  ))}
                </div>
              </div>

              <p className="testimonial-text">
                "{r.quote}"
              </p>

              <div className="testimonial-author">
                <div className="author-avatar-box">
                  <span className="author-avatar">{r.avatar}</span>
                </div>
                <div className="author-details">
                  <strong className="author-name">{r.name}</strong>
                  <span className="author-role">{r.role} • {r.business}</span>
                </div>
              </div>
            </div>
          ))}
        </div>
      </div>
    </section>
  );
}
