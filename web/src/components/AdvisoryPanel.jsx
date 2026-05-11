import { motion } from 'framer-motion'

export default function AdvisoryPanel({ advisory }) {
  if (!advisory) return null

  const { plain_explanation, first_aid_steps, urgency_reason,
          when_to_seek_help, local_tips, disclaimer } = advisory

  return (
    <motion.div
      initial={{ opacity: 0, y: 12 }}
      animate={{ opacity: 1, y: 0 }}
      transition={{ delay: 0.2 }}
      className="space-y-4"
    >
      <h3 className="font-semibold text-gray-800">Health Advisory</h3>

      {/* Explanation */}
      <div className="bg-blue-50 rounded-xl p-4">
        <p className="text-sm text-blue-900 leading-relaxed">{plain_explanation}</p>
        {urgency_reason && (
          <p className="text-xs text-blue-600 mt-2 font-medium">{urgency_reason}</p>
        )}
      </div>

      {/* First aid steps */}
      {first_aid_steps?.length > 0 && (
        <div className="space-y-2">
          <p className="text-sm font-semibold text-gray-700">First Aid Steps</p>
          <div className="space-y-2">
            {first_aid_steps.map((step, i) => (
              <div key={i} className="flex items-start gap-3 bg-gray-50 rounded-xl px-4 py-3">
                <span className="w-5 h-5 rounded-full bg-brand-500 text-white text-xs
                                 font-bold flex items-center justify-center shrink-0 mt-0.5">
                  {i + 1}
                </span>
                <p className="text-sm text-gray-700 leading-relaxed">{step}</p>
              </div>
            ))}
          </div>
        </div>
      )}

      {/* When to seek help */}
      {when_to_seek_help && (
        <div className="bg-red-50 border border-red-100 rounded-xl px-4 py-3">
          <p className="text-xs font-bold text-red-700 mb-1">Seek immediate help if:</p>
          <p className="text-sm text-red-800">{when_to_seek_help}</p>
        </div>
      )}

      {/* Local tips */}
      {local_tips && (
        <div className="bg-green-50 border border-green-100 rounded-xl px-4 py-3">
          <p className="text-xs font-bold text-green-700 mb-1">Local tips</p>
          <p className="text-sm text-green-800">{local_tips}</p>
        </div>
      )}

      {/* Disclaimer */}
      {disclaimer && (
        <div className="bg-red-50 border-l-4 border-red-400 rounded-r-xl px-4 py-3">
          <p className="text-xs text-red-800 leading-relaxed">{disclaimer}</p>
        </div>
      )}
    </motion.div>
  )
}
