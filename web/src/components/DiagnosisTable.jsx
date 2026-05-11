import { motion } from 'framer-motion'
import ConfidenceBar from './ConfidenceBar'
import UrgencyBadge from './UrgencyBadge'
import { AlertCircle } from 'lucide-react'

export default function DiagnosisTable({ predictions, lowConfidence }) {
  return (
    <div className="space-y-3">
      <h3 className="font-semibold text-gray-800">AI Diagnostic Results</h3>

      {lowConfidence && (
        <div className="flex items-start gap-2 bg-amber-50 border border-amber-200
                        rounded-xl px-4 py-3">
          <AlertCircle size={16} className="text-amber-600 mt-0.5 shrink-0" />
          <p className="text-sm text-amber-800">
            <span className="font-semibold">Unclear result</span> — AI confidence is below 60%.
            Please consult a dermatologist rather than relying on this result.
          </p>
        </div>
      )}

      <div className="space-y-2">
        {predictions.map((p, i) => (
          <motion.div
            key={p.class_id}
            initial={{ opacity: 0, x: -12 }}
            animate={{ opacity: 1, x: 0 }}
            transition={{ delay: i * 0.1 }}
            className={`bg-white rounded-xl border p-4 space-y-2.5
              ${i === 0 ? 'border-brand-200 shadow-sm' : 'border-gray-100'}`}
          >
            <div className="flex items-center justify-between gap-2">
              <div className="flex items-center gap-2.5">
                <span className={`w-6 h-6 rounded-full flex items-center justify-center text-xs font-bold
                  ${i === 0 ? 'bg-brand-500 text-white' : 'bg-gray-100 text-gray-500'}`}>
                  {p.rank}
                </span>
                <div>
                  <p className={`font-semibold text-sm ${i === 0 ? 'text-gray-900' : 'text-gray-700'}`}>
                    {p.disease}
                  </p>
                  <p className="text-xs text-gray-400">{p.code}</p>
                </div>
              </div>
              <UrgencyBadge urgency={p.urgency} />
            </div>
            <ConfidenceBar confidence={p.confidence} urgency={p.urgency} />
          </motion.div>
        ))}
      </div>
    </div>
  )
}
