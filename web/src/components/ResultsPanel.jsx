import { motion } from 'framer-motion'
import GradCamViewer from './GradCamViewer'
import DiagnosisTable from './DiagnosisTable'
import AdvisoryPanel from './AdvisoryPanel'
import UrgencyBadge from './UrgencyBadge'

export default function ResultsPanel({ result, advisory, imageUrl, onReset, onDownloadReport }) {
  const topUrgency = result?.top_prediction?.urgency || 'YELLOW'

  return (
    <motion.div
      initial={{ opacity: 0 }}
      animate={{ opacity: 1 }}
      className="space-y-6"
    >
      {/* Top bar: urgency + actions */}
      <div className="flex items-center justify-between flex-wrap gap-3">
        <UrgencyBadge urgency={topUrgency} large />
        <div className="flex gap-2">
          <button onClick={onReset} className="btn-outline text-sm py-2 px-4">
            ← New Analysis
          </button>
          <button onClick={onDownloadReport} className="btn-primary text-sm py-2 px-4">
            Download PDF
          </button>
        </div>
      </div>

      {/* Images */}
      <div className="card">
        <GradCamViewer originalUrl={imageUrl} gradcamB64={result.gradcam_b64} />
      </div>

      {/* Diagnoses */}
      <div className="card">
        <DiagnosisTable
          predictions={result.predictions}
          lowConfidence={result.low_confidence}
        />
      </div>

      {/* Advisory */}
      {advisory && (
        <div className="card">
          <AdvisoryPanel advisory={advisory} />
        </div>
      )}

      <button
        onClick={onDownloadReport}
        className="btn-primary w-full justify-center text-base py-3.5"
      >
        Generate & Download Full PDF Report
      </button>
    </motion.div>
  )
}
