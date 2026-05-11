const URGENCY_COLOR = {
  RED:    'bg-red-500',
  YELLOW: 'bg-amber-400',
  GREEN:  'bg-green-500',
}

export default function ConfidenceBar({ confidence, urgency }) {
  const pct = Math.round(confidence * 100)
  const color = URGENCY_COLOR[urgency] || 'bg-blue-500'

  return (
    <div className="flex items-center gap-3 w-full">
      <div className="flex-1 bg-gray-100 rounded-full h-2.5 overflow-hidden">
        <div
          className={`h-full rounded-full conf-fill ${color}`}
          style={{ width: `${pct}%` }}
        />
      </div>
      <span className="text-sm font-semibold text-gray-700 w-12 text-right">{pct}%</span>
    </div>
  )
}
