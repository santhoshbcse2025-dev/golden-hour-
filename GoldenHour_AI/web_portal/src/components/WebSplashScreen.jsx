import { useEffect, useState } from 'react';
import { ArrowRight, ShieldAlert, Sparkles } from 'lucide-react';

export default function WebSplashScreen({ onComplete }) {
  const [progress, setProgress] = useState(12);

  useEffect(() => {
    const pTimer = setInterval(() => {
      setProgress((prev) => (prev >= 100 ? 100 : prev + 16));
    }, 260);
    const doneTimer = setTimeout(onComplete, 2100);
    return () => {
      clearInterval(pTimer);
      clearTimeout(doneTimer);
    };
  }, [onComplete]);

  return (
    <div
      style={{
        minHeight: '100vh',
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'center',
        padding: 24,
      }}
    >
      <div
        className="neon-glass"
        style={{
          width: '100%',
          maxWidth: 520,
          padding: '44px 36px',
          textAlign: 'center',
          background:
            'linear-gradient(145deg, rgba(255,255,255,0.96), rgba(255,251,235,0.92))',
        }}
      >
        <div
          className="gold-pill"
          style={{
            display: 'inline-flex',
            alignItems: 'center',
            gap: 7,
            padding: '6px 14px',
            borderRadius: 999,
            fontSize: 11,
            fontWeight: 800,
            letterSpacing: 1.1,
            marginBottom: 24,
          }}
        >
          <Sparkles size={14} /> GOLDEN HOUR AI • COMMAND NETWORK
        </div>

        <div style={{ margin: '0 auto 20px' }}>
          <img
            src="/golden_hour_logo.png"
            alt="Golden Hour AI Health"
            style={{
              width: 240,
              height: 'auto',
              borderRadius: 18,
              boxShadow: '0 14px 32px rgba(217, 119, 6, 0.22)',
            }}
          />
        </div>

        <h1
          className="display-font"
          style={{ margin: '0 0 10px', fontSize: 36, fontWeight: 800, letterSpacing: '-0.8px' }}
        >
          Golden<span style={{ color: '#d97706' }}>Hour</span> AI
        </h1>

        <p style={{ margin: '0 0 26px', fontSize: 14.5, color: '#57534e', lineHeight: 1.55 }}>
          Initializing real-time emergency coordination for{' '}
          <strong>Dispatchers</strong>, <strong>Ambulance Drivers</strong>, and{' '}
          <strong>Hospitals</strong>...
        </p>

        <div
          style={{
            width: '100%',
            maxWidth: 260,
            height: 7,
            margin: '0 auto 22px',
            borderRadius: 999,
            background: '#fef3c7',
            overflow: 'hidden',
          }}
        >
          <div
            style={{
              width: `${progress}%`,
              height: '100%',
              background: 'linear-gradient(90deg, #f59e0b, #d97706)',
              transition: 'width 0.25s ease',
            }}
          />
        </div>

        <button
          onClick={onComplete}
          className="btn-neon-primary"
          style={{
            display: 'inline-flex',
            alignItems: 'center',
            gap: 8,
            padding: '11px 22px',
            borderRadius: 14,
            fontWeight: 800,
            fontSize: 13.5,
            cursor: 'pointer',
          }}
        >
          Enter 3-Mode Command Portal <ArrowRight size={16} />
        </button>
      </div>
    </div>
  );
}
