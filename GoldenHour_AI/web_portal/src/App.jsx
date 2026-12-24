import { useEffect, useState } from 'react';
import {
  Activity,
  Ambulance,
  ArrowLeft,
  ArrowRight,
  Building2,
  Clock,
  Globe2,
  HeartPulse,
  Languages,
  MapPin,
  Radio,
  Server,
  ShieldAlert,
  ShieldCheck,
  Sparkles,
} from 'lucide-react';
import {
  fetchAmbulances,
  fetchEmergencies,
  fetchHospitals,
  getApiBaseUrl,
  setApiBaseUrl,
} from './api/client';
import AmbulanceView from './components/AmbulanceView';
import DispatcherView from './components/DispatcherView';
import HospitalDashboard from './components/HospitalDashboard';
import WebSplashScreen from './components/WebSplashScreen';

const ROLES = [
  {
    id: 'dispatcher',
    title: 'Dispatcher Command',
    badge: 'TRIAGE & ROUTING',
    subtitle:
      'Monitor live multilingual phone SOS reports, rank hospitals by ICU & equipment, and approve ambulance dispatch.',
    features: ['Live GPS Incident Map', '10+ Hospital Capability Scoring', 'One-Click Summary Report'],
    icon: ShieldAlert,
    gradient: 'linear-gradient(135deg, #7c3aed, #a855f7)',
  },
  {
    id: 'ambulance',
    title: 'Ambulance Driver',
    badge: 'UNIT NAVIGATION',
    subtitle:
      'Log in with Ambulance Name & Van ID, view pickup-to-hospital route, and push real-time mission status updates.',
    features: ['Custom Van ID Registration', 'Turn-by-Turn Google Maps', '1 km Hospital Approach Trigger'],
    icon: Ambulance,
    gradient: 'linear-gradient(135deg, #9333ea, #f59e0b)',
  },
  {
    id: 'hospital',
    title: 'Hospital Staff',
    badge: 'ER & ICU READINESS',
    subtitle:
      'Pin hospital location on map or GPS, manage live ICU/bed counts, and receive automatic 1 km pre-arrival alerts.',
    features: ['Interactive Map Location Picker', 'Live ICU & Bed Controls', '1 km Pre-Arrival Alert Radar'],
    icon: Building2,
    gradient: 'linear-gradient(135deg, #d97706, #fbbf24)',
  },
];

const PIPELINE_STEPS = [
  {
    step: '01',
    title: 'Multilingual Voice & GPS',
    desc: 'Bystander speaks in Tamil, Telugu, Hindi, or English; GPS locks automatically.',
    icon: Languages,
  },
  {
    step: '02',
    title: 'AI Triage & Safe First Aid',
    desc: 'Gemini structures severity & injuries while validated KB delivers illustrated steps + voice.',
    icon: HeartPulse,
  },
  {
    step: '03',
    title: 'Human-Approved Dispatch',
    desc: 'Dispatcher reviews ranked hospitals (ICU, Cath Lab, ETA) and assigns the best ambulance.',
    icon: ShieldCheck,
  },
  {
    step: '04',
    title: '1 km Hospital Pre-Alert',
    desc: 'Driver navigates live; Hospital ER receives an automatic alert 1 km before arrival.',
    icon: Radio,
  },
];

export default function App() {
  const [showSplash, setShowSplash] = useState(true);
  const [role, setRole] = useState(null);
  const [apiUrlInput, setApiUrlInput] = useState(getApiBaseUrl());
  const [showApiConfig, setShowApiConfig] = useState(false);
  const [stats, setStats] = useState({ emergencies: 0, hospitals: 10, ambulances: 5, icuBeds: 0 });

  useEffect(() => {
    Promise.all([fetchEmergencies(), fetchHospitals(), fetchAmbulances()])
      .then(([ems, hRes, aRes]) => {
        const hosps = hRes.hospitals || [];
        const icu = hosps.reduce((sum, h) => sum + (h.icu_beds_available || 0), 0);
        setStats({
          emergencies: ems.length,
          hospitals: hosps.length,
          ambulances: (aRes.ambulances || []).length,
          icuBeds: icu,
        });
      })
      .catch(() => {});
  }, [role]);

  const saveApiUrl = () => {
    setApiBaseUrl(apiUrlInput);
    setShowApiConfig(false);
  };

  if (showSplash) {
    return <WebSplashScreen onComplete={() => setShowSplash(false)} />;
  }

  return (
    <div style={{ minHeight: '100vh', padding: '16px 22px 36px' }}>
      <div style={{ maxWidth: 1440, margin: '0 auto' }}>
        {/* Neon-White + Purple-Gold Top Bar */}
        <header
          className="neon-glass"
          style={{
            padding: '13px 22px',
            marginBottom: 20,
            display: 'flex',
            flexWrap: 'wrap',
            justifyContent: 'space-between',
            alignItems: 'center',
            gap: 12,
          }}
        >
          <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
            {role && (
              <button
                onClick={() => setRole(null)}
                style={{
                  display: 'inline-flex',
                  alignItems: 'center',
                  gap: 5,
                  padding: '8px 12px',
                  borderRadius: 12,
                  border: '1px solid rgba(168,85,247,0.3)',
                  background: '#ffffff',
                  fontWeight: 700,
                  fontSize: 12.5,
                  cursor: 'pointer',
                  color: '#4c1d95',
                }}
              >
                <ArrowLeft size={14} /> Home
              </button>
            )}
            <img
              src="/golden_hour_logo.png"
              alt="Golden Hour AI Health"
              style={{
                height: 44,
                width: 'auto',
                borderRadius: 10,
                boxShadow: '0 6px 14px rgba(217, 119, 6, 0.18)',
              }}
            />
            <div>
              <div className="display-font" style={{ fontSize: 20, fontWeight: 700, letterSpacing: '-0.4px' }}>
                Golden<span style={{ color: '#d97706' }}>Hour</span>{' '}
                <span style={{ color: '#1c1917' }}>AI</span>
              </div>
              <div style={{ fontSize: 11.5, color: '#5b5470', fontWeight: 600 }}>
                {role ? `Active Portal: ${role.toUpperCase()}` : 'AI-Powered Emergency Coordination Platform'}
              </div>
            </div>
          </div>

          <div style={{ display: 'flex', alignItems: 'center', gap: 8, flexWrap: 'wrap' }}>
            {ROLES.map((r) => (
              <button
                key={r.id}
                onClick={() => setRole(r.id)}
                className={role === r.id ? 'btn-neon-primary' : ''}
                style={{
                  padding: '8px 14px',
                  borderRadius: 12,
                  border: role === r.id ? 'none' : '1px solid rgba(168,85,247,0.25)',
                  background: role === r.id ? undefined : '#ffffff',
                  color: role === r.id ? '#ffffff' : '#0f0a1e',
                  fontWeight: 700,
                  fontSize: 12.5,
                  cursor: 'pointer',
                }}
              >
                {r.title}
              </button>
            ))}

            <button
              onClick={() => setShowApiConfig((v) => !v)}
              style={{
                display: 'inline-flex',
                alignItems: 'center',
                gap: 5,
                padding: '8px 12px',
                borderRadius: 12,
                border: '1px solid rgba(245,158,11,0.45)',
                background: '#fffbeb',
                color: '#92400e',
                fontSize: 12,
                fontWeight: 700,
                cursor: 'pointer',
              }}
            >
              <Server size={14} /> API
            </button>
          </div>
        </header>

        {showApiConfig && (
          <div className="neon-glass" style={{ padding: 14, marginBottom: 18, display: 'flex', gap: 10, alignItems: 'center', flexWrap: 'wrap' }}>
            <span style={{ fontSize: 12.5, fontWeight: 700 }}>Backend FastAPI URL:</span>
            <input
              value={apiUrlInput}
              onChange={(e) => setApiUrlInput(e.target.value)}
              style={{ flex: 1, minWidth: 240, padding: '9px 12px', borderRadius: 10, border: '1px solid rgba(168,85,247,0.3)', fontSize: 13 }}
            />
            <button onClick={saveApiUrl} className="btn-neon-primary" style={{ padding: '9px 16px', borderRadius: 10, fontWeight: 700, cursor: 'pointer' }}>
              Save URL
            </button>
          </div>
        )}

        {!role ? (
          <div style={{ display: 'flex', flexDirection: 'column', gap: 24 }}>
            {/* HERO BANNER */}
            <section
              className="neon-glass"
              style={{
                padding: '34px 36px',
                background:
                  'linear-gradient(135deg, rgba(255,255,255,0.95) 0%, rgba(245,243,255,0.92) 55%, rgba(255,251,235,0.92) 100%)',
                display: 'grid',
                gridTemplateColumns: 'minmax(300px, 1.35fr) minmax(280px, 0.95fr)',
                gap: 28,
                alignItems: 'center',
              }}
            >
              <div>
                <div style={{ display: 'inline-flex', alignItems: 'center', gap: 8, padding: '6px 14px', borderRadius: 999, fontSize: 11.5, fontWeight: 800, letterSpacing: 0.8 }} className="gold-pill">
                  <Sparkles size={14} /> GOLDEN HOUR AI • REAL-TIME EMERGENCY MESH
                </div>

                <h1 style={{ margin: '16px 0 12px', fontSize: 40, lineHeight: 1.12, fontWeight: 800, letterSpacing: '-0.8px' }}>
                  Saving Lives in the{' '}
                  <span style={{ background: 'linear-gradient(135deg, #d97706, #f59e0b)', WebkitBackgroundClip: 'text', WebkitTextFillColor: 'transparent' }}>
                    Golden Hour
                  </span>{' '}
                  with Multilingual AI.
                </h1>

                <p style={{ margin: '0 0 22px', fontSize: 15.5, lineHeight: 1.6, color: '#4c4563', maxWidth: 640 }}>
                  GoldenHour AI connects <strong>Bystanders</strong>, <strong>Emergency Dispatchers</strong>,{' '}
                  <strong>Ambulance Drivers</strong>, and <strong>Hospitals</strong> on one synchronized platform—converting
                  regional-language voice reports into structured triage, safe illustrated first aid, and capability-aware hospital routing.
                </p>

                <div style={{ display: 'flex', flexWrap: 'wrap', gap: 10 }}>
                  <button
                    onClick={() => setRole('dispatcher')}
                    className="btn-neon-primary"
                    style={{ display: 'inline-flex', alignItems: 'center', gap: 8, padding: '12px 20px', borderRadius: 14, fontWeight: 800, fontSize: 14, cursor: 'pointer' }}
                  >
                    Launch Dispatcher Command <ArrowRight size={16} />
                  </button>
                  <button
                    onClick={() => setRole('hospital')}
                    className="btn-gold"
                    style={{ display: 'inline-flex', alignItems: 'center', gap: 8, padding: '12px 20px', borderRadius: 14, fontWeight: 800, fontSize: 14, cursor: 'pointer' }}
                  >
                    Open Hospital Portal <Building2 size={16} />
                  </button>
                </div>
              </div>

              {/* Live Telemetry Grid */}
              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 12 }}>
                {[
                  { label: 'Active Reports', value: stats.emergencies, sub: 'Live PostgreSQL Feed', icon: Activity, accent: '#7c3aed' },
                  { label: 'Network Hospitals', value: stats.hospitals, sub: 'Chennai Emergency Grid', icon: Building2, accent: '#d97706' },
                  { label: 'Ambulance Units', value: stats.ambulances, sub: 'ALS & BLS Fleet Ready', icon: Ambulance, accent: '#9333ea' },
                  { label: 'ICU Capacity', value: stats.icuBeds, sub: 'Real-Time Tracked Beds', icon: HeartPulse, accent: '#e11d48' },
                ].map((m) => {
                  const Icon = m.icon;
                  return (
                    <div
                      key={m.label}
                      style={{
                        padding: 18,
                        borderRadius: 18,
                        background: 'rgba(255,255,255,0.92)',
                        border: '1px solid rgba(168,85,247,0.18)',
                        boxShadow: '0 8px 20px rgba(124,58,237,0.06)',
                      }}
                    >
                      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 8 }}>
                        <span style={{ fontSize: 12, fontWeight: 700, color: '#5b5470' }}>{m.label}</span>
                        <Icon size={17} color={m.accent} />
                      </div>
                      <div className="display-font" style={{ fontSize: 28, fontWeight: 800, color: '#0f0a1e' }}>{m.value}</div>
                      <div style={{ fontSize: 11, color: '#6b6382', fontWeight: 600, marginTop: 2 }}>{m.sub}</div>
                    </div>
                  );
                })}
              </div>
            </section>

            {/* 3 ROLE PORTAL CARDS */}
            <section>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 14 }}>
                <h2 style={{ margin: 0, fontSize: 22, fontWeight: 800 }}>Select Your Command Role</h2>
                <span className="purple-pill" style={{ fontSize: 11.5, fontWeight: 800, padding: '5px 12px', borderRadius: 999 }}>
                  4-SIDED LIVE SYNC
                </span>
              </div>

              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(300px, 1fr))', gap: 18 }}>
                {ROLES.map((r) => {
                  const Icon = r.icon;
                  return (
                    <button
                      key={r.id}
                      onClick={() => setRole(r.id)}
                      className="neon-glass neon-glass-hover"
                      style={{
                        textAlign: 'left',
                        padding: 26,
                        cursor: 'pointer',
                        display: 'flex',
                        flexDirection: 'column',
                        gap: 14,
                      }}
                    >
                      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                        <div style={{ width: 52, height: 52, borderRadius: 16, background: r.gradient, display: 'flex', alignItems: 'center', justifyContent: 'center', color: '#fff', boxShadow: '0 10px 22px rgba(124,58,237,0.22)' }}>
                          <Icon size={26} />
                        </div>
                        <span className="gold-pill" style={{ fontSize: 10.5, fontWeight: 800, padding: '4px 10px', borderRadius: 999 }}>
                          {r.badge}
                        </span>
                      </div>

                      <div>
                        <div className="display-font" style={{ fontSize: 20, fontWeight: 700, color: '#0f0a1e', marginBottom: 6 }}>
                          {r.title}
                        </div>
                        <div style={{ fontSize: 13.5, color: '#4c4563', lineHeight: 1.5 }}>{r.subtitle}</div>
                      </div>

                      <div style={{ display: 'flex', flexDirection: 'column', gap: 5, marginTop: 4 }}>
                        {r.features.map((f) => (
                          <div key={f} style={{ fontSize: 12, fontWeight: 600, color: '#5b21b6' }}>
                            ✦ {f}
                          </div>
                        ))}
                      </div>

                      <div style={{ marginTop: 'auto', paddingTop: 8, fontSize: 13.5, fontWeight: 800, color: '#7c3aed', display: 'flex', alignItems: 'center', gap: 6 }}>
                        Enter {r.title} <ArrowRight size={15} />
                      </div>
                    </button>
                  );
                })}
              </div>
            </section>

            {/* HOW GOLDENHOUR AI WORKS (ARCHITECTURE SHOWCASE) */}
            <section className="neon-glass" style={{ padding: 26 }}>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: 10, marginBottom: 18 }}>
                <div>
                  <h2 style={{ margin: 0, fontSize: 20, fontWeight: 800 }}>End-to-End Golden Hour Pipeline</h2>
                  <p style={{ margin: '4px 0 0', fontSize: 13, color: '#5b5470' }}>
                    Designed for zero-hallucination safety, regional-language inclusion, and human-in-the-loop dispatch.
                  </p>
                </div>
                <div style={{ display: 'flex', gap: 8 }}>
                  <span className="purple-pill" style={{ fontSize: 11, fontWeight: 700, padding: '5px 10px', borderRadius: 999, display: 'inline-flex', alignItems: 'center', gap: 4 }}>
                    <Globe2 size={12} /> Tamil • Telugu • Hindi • English
                  </span>
                  <span className="gold-pill" style={{ fontSize: 11, fontWeight: 700, padding: '5px 10px', borderRadius: 999, display: 'inline-flex', alignItems: 'center', gap: 4 }}>
                    <Clock size={12} /> 1 km Geo-Fence Alert
                  </span>
                </div>
              </div>

              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(230px, 1fr))', gap: 14 }}>
                {PIPELINE_STEPS.map((s) => {
                  const Icon = s.icon;
                  return (
                    <div
                      key={s.step}
                      style={{
                        padding: 18,
                        borderRadius: 16,
                        background: 'rgba(255,255,255,0.9)',
                        border: '1px solid rgba(168,85,247,0.18)',
                      }}
                    >
                      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 10 }}>
                        <span style={{ fontSize: 11.5, fontWeight: 800, color: '#d97706' }}>STEP {s.step}</span>
                        <Icon size={18} color="#7c3aed" />
                      </div>
                      <div style={{ fontWeight: 800, fontSize: 14.5, marginBottom: 5 }}>{s.title}</div>
                      <div style={{ fontSize: 12.5, color: '#5b5470', lineHeight: 1.45 }}>{s.desc}</div>
                    </div>
                  );
                })}
              </div>
            </section>
          </div>
        ) : role === 'dispatcher' ? (
          <DispatcherView />
        ) : role === 'ambulance' ? (
          <AmbulanceView />
        ) : (
          <HospitalDashboard />
        )}
      </div>
    </div>
  );
}
