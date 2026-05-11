export default function UrgencyBadge({ urgency, large = false }) {
  const config = {
    RED:    { label: '🚨 Go to Hospital Today',         cls: 'badge-red'    },
    YELLOW: { label: '⚠️ Visit Doctor Within a Week',   cls: 'badge-yellow' },
    GREEN:  { label: '✅ Monitor at Home',               cls: 'badge-green'  },
  }
  const { label, cls } = config[urgency] || config.YELLOW

  return (
    <span className={`${cls} ${large ? 'text-base px-5 py-2.5' : ''}`}>
      {label}
    </span>
  )
}
