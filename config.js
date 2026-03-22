// ─────────────────────────────────────────────────
// NIXON CAPITAL — CONFIGURATION
// ─────────────────────────────────────────────────
// Replace SUPABASE_ANON_KEY with your actual key.
// Found in: Supabase → Settings → API → anon/public
// ─────────────────────────────────────────────────

const SUPABASE_URL      = "https://jgltjtkeqheikkzdixje.supabase.co";
const SUPABASE_ANON_KEY = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImpnbHRqdGtlcWhlaWtremRpeGplIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzM2OTQ4MTAsImV4cCI6MjA4OTI3MDgxMH0.LpBccUfn6DE4HxY-WUAZVygk5ACE8Q5R6NpS33H28fw";

const FIRM_CONFIG = {
  name:     "Nixon Capital",
  tagline:  "Earn Extra Income Every Month",
  email:    "invest@nixoncapital.com",
  currency: "USD",
  symbol:   "$",

  // Investment rules
  minInvestment: 10,       // USD
  maxInvestment: 50000,    // USD

  // Example amounts shown in calculator
  exampleAmounts: [50, 100, 500, 1000, 5000, 10000],

  // Duration options
  durations: [
    { days: 14, label: "14 Days",  badge: "Minimum"    },
    { days: 30, label: "30 Days",  badge: "Popular"    },
    { days: 60, label: "60 Days",  badge: "Best Value" },
    { days: 90, label: "90 Days",  badge: "Max Return" }
  ],

  // Fee tiers (by USD amount)
  tiers: [
    { name: "Starter", min: 10,    max: 499,   fee: 25 },
    { name: "Growth",  min: 500,   max: 4999,  fee: 20 },
    { name: "Premium", min: 5000,  max: 50000, fee: 15 }
  ],

  withdrawalNoticeDays: 14
};

// Helpers
function getTier(amount) {
  return FIRM_CONFIG.tiers.find(t => amount >= t.min && amount <= t.max)
      || FIRM_CONFIG.tiers[0];
}

function fmtUSD(n) {
  return new Intl.NumberFormat('en-US', {
    style: 'currency', currency: 'USD',
    minimumFractionDigits: 0, maximumFractionDigits: 2
  }).format(n || 0);
}
