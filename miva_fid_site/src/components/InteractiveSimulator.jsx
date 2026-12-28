import React, { useState } from 'react';
import { Sparkles, QrCode, Gift, RotateCcw, CheckCircle2, Zap, ArrowRight, ShieldCheck, Star } from 'lucide-react';
import confetti from 'canvas-confetti';

export default function InteractiveSimulator() {
  const maxStamps = 10;
  const [stamps, setStamps] = useState(7);
  const [lastAction, setLastAction] = useState(null);
  const [rewardClaimed, setRewardClaimed] = useState(false);

  const handleAddStamp = () => {
    if (stamps < maxStamps) {
      const next = stamps + 1;
      setStamps(next);
      setLastAction({
        type: 'stamp',
        text: `+1 Tampon ajouté ! (${next}/${maxStamps})`,
        time: 'À l’instant'
      });

      if (next === maxStamps) {
        // Trigger celebratory confetti
        confetti({
          particleCount: 80,
          spread: 70,
          origin: { y: 0.6 }
        });
      }
    }
  };

  const handleClaimReward = () => {
    if (stamps >= maxStamps && !rewardClaimed) {
      setRewardClaimed(true);
      setLastAction({
        type: 'reward',
        text: '🎉 Récompense réclamée avec succès !',
        time: 'À l’instant'
      });
      confetti({
        particleCount: 120,
        spread: 100,
        origin: { y: 0.5 }
      });
    }
  };

  const handleReset = () => {
    setStamps(3);
    setRewardClaimed(false);
    setLastAction(null);
  };

  const isCompleted = stamps >= maxStamps;

  return (
    <section className="simulator-section" id="simulateur">
      <div className="container">
        <div className="section-header text-center">
          <div className="badge badge-primary">
            <Sparkles size={14} />
            <span>Expérience Interactive</span>
          </div>
          <h2 className="section-title">Testez le tamponnage en direct</h2>
          <p className="section-subtitle">
            Découvrez à quel point la fidélisation est simple et engageante pour vos clients comme pour vos équipes en caisse.
          </p>
        </div>

        <div className="simulator-grid">
          {/* Left Column: Merchant Stamping Terminal Controls */}
          <div className="simulator-control glass-panel">
            <div className="terminal-header">
              <div className="terminal-badge">
                <span className="live-dot"></span>
                <span>Caisse Commerçant (Scanner)</span>
              </div>
              <button onClick={handleReset} className="reset-btn" title="Réinitialiser la démo">
                <RotateCcw size={15} />
                Réinitialiser
              </button>
            </div>

            <h3 className="terminal-title">Validez le passage client en 1 clic</h3>
            <p className="terminal-desc">
              En boutique, le client présente son QR Code sur son smartphone ou scanne votre QR comptoir. La validation prend moins d'une seconde.
            </p>

            <div className="action-buttons-group">
              <button 
                onClick={handleAddStamp}
                disabled={isCompleted}
                className={`btn btn-merchant btn-lg w-full ${isCompleted ? 'btn-disabled' : ''}`}
              >
                <Zap size={18} />
                {isCompleted ? 'Carte Complétée (10/10) !' : 'Tamponner la carte (+1)'}
              </button>

              {isCompleted && (
                <button 
                  onClick={handleClaimReward}
                  disabled={rewardClaimed}
                  className={`btn btn-success btn-lg w-full ${rewardClaimed ? 'btn-disabled' : 'pulse-btn'}`}
                >
                  <Gift size={18} />
                  {rewardClaimed ? 'Récompense déjà validée' : 'Valider le cadeau offert !'}
                </button>
              )}
            </div>

            <div className="simulator-steps-mini">
              <div className="step-mini-item">
                <div className="step-number">1</div>
                <div>
                  <strong>Scan instantané</strong>
                  <small>Compatible tout smartphone Android / iPhone</small>
                </div>
              </div>
              <div className="step-mini-item">
                <div className="step-number">2</div>
                <div>
                  <strong>Anti-fraude automatique</strong>
                  <small>Délai de sécurité entre 2 scans consécutifs</small>
                </div>
              </div>
              <div className="step-mini-item">
                <div className="step-number">3</div>
                <div>
                  <strong>Client notifié</strong>
                  <small>Notification push et mise à jour immédiate</small>
                </div>
              </div>
            </div>
          </div>

          {/* Right Column: Live Client Card Screen */}
          <div className="simulator-preview">
            <div className="preview-phone glass-panel">
              <div className="preview-top-bar">
                <span className="mono">09:41</span>
                <div className="pill-status">Miva-Fid Client</div>
                <span className="mono">🇹🇬 Lomé</span>
              </div>

              {/* Dynamic Loyalty Card */}
              <div className={`preview-loyalty-card ${isCompleted ? 'card-gold-glow' : ''}`}>
                <div className="card-brand-row">
                  <div>
                    <span className="shop-sub">COMMERCE PARTENAIRE</span>
                    <h4 className="shop-name">Grill & Barbecue Tokoin</h4>
                  </div>
                  <div className="card-tier-badge">
                    <Star size={12} fill="#F59E0B" color="#F59E0B" />
                    <span>Niveau VIP</span>
                  </div>
                </div>

                {/* Stamp Slots Grid */}
                <div className="stamp-slots-grid">
                  {Array.from({ length: maxStamps }).map((_, index) => {
                    const slotNumber = index + 1;
                    const isFilled = slotNumber <= stamps;
                    return (
                      <div 
                        key={slotNumber} 
                        className={`sim-stamp-slot ${isFilled ? 'filled' : 'empty'} ${slotNumber === stamps ? 'just-stamped' : ''}`}
                      >
                        {isFilled ? (
                          <div className="stamp-inner-icon">
                            <Gift size={16} />
                          </div>
                        ) : (
                          <span className="slot-num">{slotNumber}</span>
                        )}
                      </div>
                    );
                  })}
                </div>

                {/* Progress message */}
                <div className="card-status-bar">
                  <div className="status-progress-info">
                    <strong>{stamps} / {maxStamps} Tampons</strong>
                    <span>
                      {isCompleted 
                        ? (rewardClaimed ? 'Récompense utilisée avec succès 🎉' : '🎉 1 Cocktail ou Plat Offert à réclamer !')
                        : `Plus que ${maxStamps - stamps} passage${maxStamps - stamps > 1 ? 's' : ''} pour votre cadeau`}
                    </span>
                  </div>
                </div>
              </div>

              {/* Dynamic live feed toast inside preview */}
              {lastAction && (
                <div className="live-feed-card fade-in">
                  <CheckCircle2 size={18} color="#10B981" />
                  <div className="feed-info">
                    <strong>{lastAction.text}</strong>
                    <span>{lastAction.time} • Validation en caisse</span>
                  </div>
                </div>
              )}

              {/* Security signature footer */}
              <div className="card-security-footer">
                <ShieldCheck size={14} color="#818CF8" />
                <span>Code client crypté • ID #TG-88942</span>
              </div>
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
