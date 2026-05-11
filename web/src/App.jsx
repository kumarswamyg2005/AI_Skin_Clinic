import { useState } from 'react'
import { AnimatePresence, motion } from 'framer-motion'
import Header from './components/Header'
import DisclaimerBanner from './components/DisclaimerBanner'
import ImageUploader from './components/ImageUploader'
import ResultsPanel from './components/ResultsPanel'
import BatchMode from './components/BatchMode'
import DiseasesPage from './components/DiseasesPage'
import { useAnalysis } from './hooks/useAnalysis'

const PAGE_VARIANTS = {
  initial:  { opacity: 0, y: 10 },
  animate:  { opacity: 1, y: 0 },
  exit:     { opacity: 0, y: -6 },
}

export default function App() {
  const [tab, setTab] = useState('analyze')
  const { status, result, advisory, imageUrl, analyze, downloadReport, reset } = useAnalysis()

  const handleTabChange = (newTab) => {
    if (newTab === 'analyze') reset()
    setTab(newTab)
  }

  return (
    <div className="min-h-screen bg-gray-50">
      <Header activeTab={tab} onTabChange={handleTabChange} />

      <main className="max-w-4xl mx-auto px-4 py-8 space-y-6">
        <DisclaimerBanner />

        <AnimatePresence mode="wait">
          {tab === 'analyze' && (
            <motion.div key="analyze" variants={PAGE_VARIANTS}
              initial="initial" animate="animate" exit="exit">

              {status === 'idle' || status === 'analyzing' || status === 'error' ? (
                <div className="card">
                  <div className="mb-5">
                    <h2 className="text-lg font-bold text-gray-900">Analyse Skin Image</h2>
                    <p className="text-sm text-gray-400 mt-0.5">
                      Upload a clear close-up photo of the skin lesion
                    </p>
                  </div>
                  <ImageUploader
                    onAnalyze={analyze}
                    isAnalyzing={status === 'analyzing'}
                  />
                </div>
              ) : (
                <ResultsPanel
                  result={result}
                  advisory={advisory}
                  imageUrl={imageUrl}
                  onReset={reset}
                  onDownloadReport={downloadReport}
                />
              )}
            </motion.div>
          )}

          {tab === 'batch' && (
            <motion.div key="batch" variants={PAGE_VARIANTS}
              initial="initial" animate="animate" exit="exit">
              <BatchMode />
            </motion.div>
          )}

          {tab === 'diseases' && (
            <motion.div key="diseases" variants={PAGE_VARIANTS}
              initial="initial" animate="animate" exit="exit">
              <DiseasesPage />
            </motion.div>
          )}
        </AnimatePresence>
      </main>

      <footer className="text-center text-xs text-gray-300 py-8">
        AI Skin Clinic · EfficientNet-B4 · HAM10000 + ISIC 2019 ·
        For health worker use only
      </footer>
    </div>
  )
}
