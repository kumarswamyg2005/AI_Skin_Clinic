import { useCallback, useState } from 'react'
import { useDropzone } from 'react-dropzone'
import { motion, AnimatePresence } from 'framer-motion'

const SKIN_TONES = [
  '', 'Very Light (Type I)', 'Light (Type II)', 'Medium (Type III)',
  'Olive (Type IV)', 'Brown (Type V)', 'Dark Brown/Black (Type VI)',
]

export default function ImageUploader({ onAnalyze, isAnalyzing }) {
  const [preview, setPreview] = useState(null)
  const [file, setFile]       = useState(null)
  const [showMeta, setShowMeta] = useState(false)
  const [meta, setMeta] = useState({
    age: '', gender: '', skinTone: '', symptoms: '', clinicName: '',
  })

  const onDrop = useCallback((accepted) => {
    if (!accepted.length) return
    const f = accepted[0]
    setFile(f)
    setPreview(URL.createObjectURL(f))
  }, [])

  const { getRootProps, getInputProps, isDragActive } = useDropzone({
    onDrop,
    accept: { 'image/jpeg': [], 'image/png': [] },
    maxFiles: 1,
    maxSize: 20 * 1024 * 1024,
  })

  const clear = (e) => {
    e.stopPropagation()
    setPreview(null)
    setFile(null)
  }

  const handleAnalyze = () => {
    if (!file) return
    onAnalyze(file, {
      age:        meta.age        ? parseInt(meta.age) : undefined,
      gender:     meta.gender     || undefined,
      skinTone:   meta.skinTone   || undefined,
      symptoms:   meta.symptoms   || undefined,
      clinicName: meta.clinicName || undefined,
    })
  }

  return (
    <div className="space-y-4">
      {/* Drop zone */}
      <div
        {...getRootProps()}
        className={`relative border-2 border-dashed rounded-2xl transition-all duration-200 cursor-pointer
          ${isDragActive
            ? 'border-brand-500 bg-brand-50'
            : 'border-gray-200 hover:border-brand-400 hover:bg-gray-50'}
          ${preview ? 'border-brand-500' : ''}`}
      >
        <input {...getInputProps()} />

        {preview ? (
          <div className="relative">
            <img
              src={preview}
              alt="Skin photo preview"
              className="w-full max-h-72 object-contain rounded-2xl"
            />
            <button
              onClick={clear}
              className="absolute top-3 right-3 bg-white/90 hover:bg-white text-gray-700
                         rounded-full w-7 h-7 flex items-center justify-center shadow
                         text-sm font-bold transition-colors"
            >
              ✕
            </button>
            <div className="absolute bottom-3 left-3 bg-black/50 text-white text-xs
                            px-3 py-1 rounded-full">
              {file?.name}
            </div>
          </div>
        ) : (
          <div className="flex flex-col items-center justify-center py-14 px-6 text-center">
            <div className="w-14 h-14 rounded-2xl bg-brand-50 flex items-center justify-center
                            mb-4 text-2xl">
              📷
            </div>
            <p className="font-semibold text-gray-700 mb-1">
              {isDragActive ? 'Drop the image here' : 'Drag & drop skin photo'}
            </p>
            <p className="text-sm text-gray-400 mb-3">or click to browse files</p>
            <p className="text-xs text-gray-300">JPEG or PNG · max 20 MB</p>
            <p className="text-xs text-gray-400 mt-3 max-w-xs">
              Best results: clear close-up in natural light, lesion centred in frame
            </p>
          </div>
        )}
      </div>

      {/* Optional patient details */}
      {preview && (
        <motion.div
          initial={{ opacity: 0, y: -4 }}
          animate={{ opacity: 1, y: 0 }}
          className="card !p-4 space-y-3"
        >
          <button
            onClick={() => setShowMeta(v => !v)}
            className="w-full flex items-center justify-between text-sm font-medium
                       text-gray-600 hover:text-gray-800"
          >
            <span>Patient Details <span className="text-gray-400 font-normal">(optional)</span></span>
            <span className={`text-xs text-gray-400 transition-transform inline-block
              ${showMeta ? 'rotate-180' : ''}`}>▼</span>
          </button>

          <AnimatePresence>
            {showMeta && (
              <motion.div
                initial={{ height: 0, opacity: 0 }}
                animate={{ height: 'auto', opacity: 1 }}
                exit={{ height: 0, opacity: 0 }}
                className="overflow-hidden"
              >
                <div className="grid grid-cols-2 gap-3 pt-2">
                  <div>
                    <label className="block text-xs text-gray-500 mb-1">Age</label>
                    <input
                      type="number" min={0} max={120} placeholder="e.g. 45"
                      value={meta.age}
                      onChange={e => setMeta(m => ({ ...m, age: e.target.value }))}
                      className="w-full border border-gray-200 rounded-lg px-3 py-2 text-sm
                                 focus:outline-none focus:ring-2 focus:ring-brand-500/30
                                 focus:border-brand-500"
                    />
                  </div>
                  <div>
                    <label className="block text-xs text-gray-500 mb-1">Gender</label>
                    <select
                      value={meta.gender}
                      onChange={e => setMeta(m => ({ ...m, gender: e.target.value }))}
                      className="w-full border border-gray-200 rounded-lg px-3 py-2 text-sm
                                 focus:outline-none focus:ring-2 focus:ring-brand-500/30
                                 focus:border-brand-500"
                    >
                      <option value="">Select</option>
                      <option value="male">Male</option>
                      <option value="female">Female</option>
                      <option value="other">Other</option>
                    </select>
                  </div>
                  <div className="col-span-2">
                    <label className="block text-xs text-gray-500 mb-1">Skin Tone</label>
                    <select
                      value={meta.skinTone}
                      onChange={e => setMeta(m => ({ ...m, skinTone: e.target.value }))}
                      className="w-full border border-gray-200 rounded-lg px-3 py-2 text-sm
                                 focus:outline-none focus:ring-2 focus:ring-brand-500/30
                                 focus:border-brand-500"
                    >
                      {SKIN_TONES.map(t => (
                        <option key={t} value={t}>{t || 'Select skin tone'}</option>
                      ))}
                    </select>
                  </div>
                  <div className="col-span-2">
                    <label className="block text-xs text-gray-500 mb-1">Additional Symptoms</label>
                    <input
                      type="text" placeholder="e.g. itching, bleeding, pain"
                      value={meta.symptoms}
                      onChange={e => setMeta(m => ({ ...m, symptoms: e.target.value }))}
                      className="w-full border border-gray-200 rounded-lg px-3 py-2 text-sm
                                 focus:outline-none focus:ring-2 focus:ring-brand-500/30
                                 focus:border-brand-500"
                    />
                  </div>
                  <div className="col-span-2">
                    <label className="block text-xs text-gray-500 mb-1">Health Centre / Clinic</label>
                    <input
                      type="text" placeholder="e.g. PHC Vadnagar"
                      value={meta.clinicName}
                      onChange={e => setMeta(m => ({ ...m, clinicName: e.target.value }))}
                      className="w-full border border-gray-200 rounded-lg px-3 py-2 text-sm
                                 focus:outline-none focus:ring-2 focus:ring-brand-500/30
                                 focus:border-brand-500"
                    />
                  </div>
                </div>
              </motion.div>
            )}
          </AnimatePresence>
        </motion.div>
      )}

      {/* Analyse button */}
      {preview && (
        <motion.button
          initial={{ opacity: 0, y: 4 }}
          animate={{ opacity: 1, y: 0 }}
          onClick={handleAnalyze}
          disabled={isAnalyzing}
          className="btn-primary w-full justify-center text-base py-3.5"
        >
          {isAnalyzing ? (
            <>
              <svg className="animate-spin h-5 w-5" viewBox="0 0 24 24" fill="none">
                <circle className="opacity-25" cx="12" cy="12" r="10"
                        stroke="currentColor" strokeWidth="4"/>
                <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v8H4z"/>
              </svg>
              Analysing…
            </>
          ) : (
            'Analyse Skin Image'
          )}
        </motion.button>
      )}
    </div>
  )
}
