/**
 * MIVA-FID LANDING PAGE — INTERACTIVE ENGINE
 */

// State
let currentPersona = 'merchant';
let simAmount = 2500;
let currentPoints = 1450;
let currentStamps = 8;
const maxStamps = 10;
let isYearlyBilling = false;

// Initialize on DOM Loaded
document.addEventListener('DOMContentLoaded', () => {
  initStamps();
  initCounters();
  updateRoiCalc();
});

/* -------------------------------------------------------------------------- */
/* 1. PERSONA SWITCHER (COMMERÇANTS vs CLIENTS)                              */
/* -------------------------------------------------------------------------- */
function switchPersona(persona) {
  currentPersona = persona;
  const btnMerchant = document.getElementById('btnMerchant');
  const btnCustomer = document.getElementById('btnCustomer');
  const heroBadge = document.getElementById('heroBadgeText');
  const heroTitle = document.getElementById('heroTitle');
  const heroSubtitle = document.getElementById('heroSubtitle');
  const heroPrimaryCta = document.getElementById('heroPrimaryCta');
  const merchantOnlyElements = document.querySelectorAll('.merchant-only');

  if (persona === 'merchant') {
    btnMerchant.classList.add('active');
    btnCustomer.classList.remove('active');
    
    heroBadge.textContent = "La fidélité nouvelle génération à Lomé & en Afrique de l'Ouest";
    heroTitle.innerHTML = 'Transformez chaque client de passage en <span class="gradient-text">habitué fidèle</span>.';
    heroSubtitle.textContent = "Finies les cartes en carton perdues. Scannez un QR code en 1 seconde, récoltez les coordonnées de vos clients et automatisez vos SMS marketing.";
    heroPrimaryCta.textContent = "Créer mon programme gratuit";
    
    merchantOnlyElements.forEach(el => el.style.display = '');
  } else {
    btnCustomer.classList.add('active');
    btnMerchant.classList.remove('active');
    
    heroBadge.textContent = "L'application de fidélité préférée des Togolais";
    heroTitle.innerHTML = 'Toutes vos récompenses réunies dans <span class="gradient-text">une seule carte</span>.';
    heroSubtitle.textContent = "Ne perdez plus jamais vos cartes tampons. Cumulez des points dans tous vos restaurants et boutiques préférés de Lomé sur votre smartphone.";
    heroPrimaryCta.textContent = "Rejoindre le club Miva-Fid (Gratuit)";
    
    merchantOnlyElements.forEach(el => el.style.display = 'none');
  }

  // Refresh Lucide icons if any changed
  if (window.lucide) lucide.createIcons();
}

/* -------------------------------------------------------------------------- */
/* 2. INTERACTIVE SIMULATOR (LIVE POS & STAMP SYSTEM)                         */
/* -------------------------------------------------------------------------- */
function initStamps() {
  const stampGrid = document.getElementById('stampGrid');
  if (!stampGrid) return;
  stampGrid.innerHTML = '';

  for (let i = 1; i <= maxStamps; i++) {
    const dot = document.createElement('div');
    dot.className = `stamp-dot ${i <= currentStamps ? 'stamped' : ''}`;
    dot.id = `stamp-${i}`;
    dot.innerHTML = i <= currentStamps ? '✓' : i;
    stampGrid.appendChild(dot);
  }
}

function setSimAmount(amount, btnEl) {
  simAmount = amount;
  document.querySelectorAll('.amount-chip').forEach(b => b.classList.remove('active'));
  btnEl.classList.add('active');
  
  const display = document.getElementById('simAmountDisplay');
  if (display) {
    display.textContent = new Intl.NumberFormat('fr-FR').format(amount);
  }
}

function triggerSimulatedScan() {
  const laserBox = document.getElementById('scanLaserBox');
  const btn = document.getElementById('btnTriggerScan');
  const rewardToast = document.getElementById('simRewardToast');
  
  if (btn.disabled) return;
  btn.disabled = true;
  laserBox.classList.add('active');

  // Play a soft futuristic chime using Web Audio API
  playAudioChime(true);

  setTimeout(() => {
    laserBox.classList.remove('active');
    btn.disabled = false;

    // Calculate earned points & new stamp
    const earnedPoints = Math.floor(simAmount / 10);
    currentPoints += earnedPoints;
    
    const pointsDisplay = document.getElementById('simPointsDisplay');
    if (pointsDisplay) {
      pointsDisplay.textContent = `${new Intl.NumberFormat('fr-FR').format(currentPoints)} pts`;
    }

    if (currentStamps < maxStamps) {
      currentStamps++;
      const stampEl = document.getElementById(`stamp-${currentStamps}`);
      if (stampEl) {
        stampEl.classList.add('stamped');
        stampEl.innerHTML = '✓';
      }
    }

    // Trigger celebration if full
    if (currentStamps >= maxStamps) {
      rewardToast.classList.add('show');
      triggerConfetti();
      playAudioChime(false); // Victory sound
      
      setTimeout(() => {
        // Reset after 6 seconds for continuous play
        currentStamps = 8;
        initStamps();
        rewardToast.classList.remove('show');
      }, 6000);
    }

  }, 1000);
}

function triggerConfetti() {
  if (typeof confetti === 'function') {
    confetti({
      particleCount: 80,
      spread: 70,
      origin: { y: 0.6 },
      colors: ['#4F46E5', '#10B981', '#F59E0B', '#FFFFFF']
    });
  }
}

// Web Audio API synthesised chime (no external audio file required)
function playAudioChime(isScan) {
  try {
    const AudioCtx = window.AudioContext || window.webkitAudioContext;
    if (!AudioCtx) return;
    const ctx = new AudioCtx();
    const osc = ctx.createOscillator();
    const gain = ctx.createGain();

    osc.connect(gain);
    gain.connect(ctx.destination);

    if (isScan) {
      osc.frequency.setValueAtTime(587.33, ctx.currentTime); // D5
      osc.frequency.exponentialRampToValueAtTime(880, ctx.currentTime + 0.15); // A5
      gain.gain.setValueAtTime(0.08, ctx.currentTime);
      gain.gain.exponentialRampToValueAtTime(0.001, ctx.currentTime + 0.2);
      osc.start(ctx.currentTime);
      osc.stop(ctx.currentTime + 0.2);
    } else {
      // Victory Fanfare Chord
      osc.frequency.setValueAtTime(523.25, ctx.currentTime); // C5
      osc.frequency.exponentialRampToValueAtTime(1046.50, ctx.currentTime + 0.3); // C6
      gain.gain.setValueAtTime(0.12, ctx.currentTime);
      gain.gain.exponentialRampToValueAtTime(0.001, ctx.currentTime + 0.45);
      osc.start(ctx.currentTime);
      osc.stop(ctx.currentTime + 0.45);
    }
  } catch (e) {
    // Audio context not allowed without prior user gesture
  }
}

/* -------------------------------------------------------------------------- */
/* 3. ROI CALCULATOR                                                          */
/* -------------------------------------------------------------------------- */
function updateRoiCalc() {
  const sliderClients = document.getElementById('sliderClients');
  const sliderBasket = document.getElementById('sliderBasket');
  if (!sliderClients || !sliderBasket) return;

  const clientsPerDay = parseInt(sliderClients.value);
  const basketVal = parseInt(sliderBasket.value);

  // Update slider label texts
  document.getElementById('sliderClientsVal').textContent = `${clientsPerDay} clients / jour`;
  document.getElementById('sliderBasketVal').textContent = `${new Intl.NumberFormat('fr-FR').format(basketVal)} FCFA`;

  // Calculation: +25% return visits on monthly client volume (30 days)
  const totalMonthlyVisits = clientsPerDay * 26; // 26 business days/mo
  const extraVisits = Math.round(totalMonthlyVisits * 0.20);
  const extraRevenue = extraVisits * basketVal;
  const roiMultiple = Math.max(1, Math.round(extraRevenue / 15000));

  document.getElementById('roiRevenueVal').textContent = `+ ${new Intl.NumberFormat('fr-FR').format(extraRevenue)} FCFA`;
  document.getElementById('roiClientsCount').textContent = `+ ${extraVisits}`;
  const roiRatioEl = document.querySelector('.roi-mini-item .text-emerald');
  if (roiRatioEl) {
    roiRatioEl.textContent = `x${roiMultiple}`;
  }
}

/* -------------------------------------------------------------------------- */
/* 4. PRICING PERIOD TOGGLE                                                   */
/* -------------------------------------------------------------------------- */
function togglePricingPeriod(isYearly) {
  isYearlyBilling = isYearly;
  const pricePro = document.getElementById('priceProVal');
  const priceEnt = document.getElementById('priceEnterpriseVal');
  const monthlyLbl = document.getElementById('monthlyLabel');
  const yearlyLbl = document.getElementById('yearlyLabel');

  if (isYearly) {
    // 20% discount on annual payment
    if (pricePro) pricePro.textContent = "12 000";
    if (priceEnt) priceEnt.textContent = "28 000";
    yearlyLbl.style.color = "#FFF";
    monthlyLbl.style.color = "#9CA3AF";
  } else {
    if (pricePro) pricePro.textContent = "15 000";
    if (priceEnt) priceEnt.textContent = "35 000";
    monthlyLbl.style.color = "#FFF";
    yearlyLbl.style.color = "#9CA3AF";
  }
}

/* -------------------------------------------------------------------------- */
/* 5. FAQ ACCORDION                                                           */
/* -------------------------------------------------------------------------- */
function toggleFaq(btnEl) {
  const item = btnEl.closest('.faq-item');
  const isOpen = item.classList.contains('open');
  
  // Close all other items
  document.querySelectorAll('.faq-item').forEach(i => i.classList.remove('open'));
  
  if (!isOpen) {
    item.classList.add('open');
  }
}

/* -------------------------------------------------------------------------- */
/* 6. MODAL HANDLING & FORMS                                                  */
/* -------------------------------------------------------------------------- */
function openDemoModal(mode) {
  const modal = document.getElementById('demoModal');
  const formView = document.getElementById('modalFormView');
  const successView = document.getElementById('modalSuccessView');
  const modalTitle = document.getElementById('modalTitle');
  const modalSubtitle = document.getElementById('modalSubtitle');

  if (formView && successView) {
    formView.classList.remove('hidden');
    successView.classList.add('hidden');
  }

  if (mode === 'login') {
    modalTitle.textContent = "Espace Commerçant Miva-Fid";
    modalSubtitle.textContent = "Connectez-vous à votre tableau de bord";
  } else {
    modalTitle.textContent = "Démarrer avec Miva-Fid";
    modalSubtitle.textContent = "Configurez votre premier programme de fidélité en 2 minutes.";
  }

  modal.classList.add('active');
}

function closeDemoModal() {
  document.getElementById('demoModal').classList.remove('active');
}

function handleModalSubmit(e) {
  e.preventDefault();
  const formView = document.getElementById('modalFormView');
  const successView = document.getElementById('modalSuccessView');
  
  formView.classList.add('hidden');
  successView.classList.remove('hidden');
  triggerConfetti();
}

function handleQuickSubmit(e) {
  e.preventDefault();
  openDemoModal('signup');
  const shopName = document.getElementById('quickCommerceName').value;
  const phone = document.getElementById('quickPhone').value;
  
  if (shopName) document.getElementById('modalShop').value = shopName;
  if (phone) document.getElementById('modalTel').value = phone;
}

/* -------------------------------------------------------------------------- */
/* 7. ANIMATED COUNTERS ON SCROLL                                             */
/* -------------------------------------------------------------------------- */
function initCounters() {
  const counters = document.querySelectorAll('.counter');
  let hasAnimated = false;

  const observer = new IntersectionObserver((entries) => {
    entries.forEach(entry => {
      if (entry.isIntersecting && !hasAnimated) {
        hasAnimated = true;
        counters.forEach(counter => {
          const target = +counter.getAttribute('data-target');
          const duration = 1200;
          const step = Math.ceil(target / (duration / 20));
          let current = 0;

          const timer = setInterval(() => {
            current += step;
            if (current >= target) {
              counter.textContent = new Intl.NumberFormat('fr-FR').format(target);
              clearInterval(timer);
            } else {
              counter.textContent = new Intl.NumberFormat('fr-FR').format(current);
            }
          }, 20);
        });
      }
    });
  }, { threshold: 0.3 });

  const metricsBar = document.querySelector('.metrics-bar');
  if (metricsBar) observer.observe(metricsBar);
}
