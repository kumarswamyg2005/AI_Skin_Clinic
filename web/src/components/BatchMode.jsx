import { useState, useCallback } from 'react'
import { useDropzone } from 'react-dropzone'
import { motion } from 'framer-motion'
import { analyzeImage } from '../services/api'
import Papa from 'papaparse'

const STATUS_BADGE = {
  ok:             { label: 'Done',            cls: 'bg-green-100 text-green-700'  },
  low_confidence: { label: 'Low confidence',  cls: 'bg-amber-100 text-amber-700'  },
  error:          { label: 'Error',           cls: 'bg-red-100 text-red-700'      },
  rejected:       { label: 'Rejected',        cls: 'bg-red-100 text-red-600'      },
  processing:     { label: 'Processing…',     cls: 'bg-blue-100 text-blue-600'    },
}

const URGENCY_PILL = {
  RED:    'bg-red-100 text-red-700',
  YELLOW: 'bg-amber-100 text-amber-700',
  GREEN:  'bg-green-100 text-green-700',
}

export default function BatchMode() {
  const [files, setFiles]     = useState([])
  const [rows, setRows]       = useState([])
  const [running, setRunning] = useState(false)
  const [done, setDone]       = useState(false)

  const onDrop = useCallback((accepted) => {
    setFiles(accepted)
    setRows([])
    setDone(false)
  }, [])

  const { getRootProps, getInputProps, isDragActive } = useDropzone({
    onDrop,
    accept: { 'image/jpeg': [], 'image/png': [] },
    multiple: true,
    maxSize: 20 * 1024 * 1024,
  })

  const runBatch = async () => {
    setRunning(true)
    setDone(false)

    for (const file of files) {
      setRows(r => [...r, { filename: file.name, status: 'processing' }])

      try {
        const data = await analyzeImage(file)
        const top  = data.analysis.top_prediction
        const adv  = data.advisory
        const row = {
          filename:          file.name,
          status:            data.analysis.low_confidence ? 'low_confidence' : 'ok',
          top_disease:       top.disease,
          confidence:        top.confidence_pct,
          urgency:           top.urgency,
          plain_explanation: adv?.plain_explanation || '',
          first_aid_1:       adv?.first_aid_steps?.[0] || '',
          first_aid_2:       adv?.first_aid_steps?.[1] || '',
          first_aid_3:       adv?.first_aid_steps?.[2] || '',
          reason:            '',
        }
        setRows(r => r.map(x => x.filename === file.name ? row : x))
      } catch (err) {
        const msg = err.response?.data?.detail?.message || err.message || 'Unknown error'
        setRows(r => r.map(x => x.filename === file.name
          ? { filename: file.name, status: 'error', reason: msg,
              top_disease: '', confidence: '', urgency: '',
              plain_explanation: '', first_aid_1: '', first_aid_2: '', first_aid_3: '' }
          : x))
      }
    }

    setRunning(false)
    setDone(true)
  }

  const downloadCsv = () => {
    const csv  = Papa.unparse(rows)
    const blob = new Blob([csv], { type: 'text/csv' })
    const url  = URL.createObjectURL(blob)
    const a    = document.createElement('a')
    a.href = url
    a.download = `skin_batch_results_${Date.now()}.csv`
    a.click()
    URL.revokeObjectURL(url)
  }

  return (
    <div className="space-y-6">
      <div className="card">
        <h2 className="font-semibold text-gray-800 mb-1">Batch Analysis</h2>
        <p className="text-sm text-gray-500 mb-4">
          Upload multiple skin photos at once. Results download as a CSV file.
        </p>

        <div
          {...getRootProps()}
          className={`border-2 border-dashed rounded-xl px-6 py-10 text-center cursor-pointer
            transition-all duration-200
            ${isDragActive
              ? 'border-brand-500 bg-brand-50'
              : 'border-gray-200 hover:border-brand-400 hover:bg-gray-50'}`}
        >
          <input {...getInputProps()} />
          <p className="text-3xl mb-3">📂</p>
          <p className="font-medium text-gray-600">
            {isDragActive ? 'Drop images here' : 'Drag & drop multiple skin photos'}
          </p>
          <p className="text-sm text-gray-400 mt-1">or click to browse · JPEG / PNG</p>
        </div>

        {files.length > 0 && (
          <div className="mt-3 flex items-center justify-between">
            <p className="text-sm text-gray-500">
              {files.length} image{files.length > 1 ? 's' : ''} selected
            </p>
            <div className="flex gap-2">
              {done && (
                <button onClick={downloadCsv} className="btn-outline text-sm py-2 px-4">
                  Download CSV
                </button>
              )}
              <button
                onClick={runBatch}
                disabled={running}
                className="btn-primary text-sm py-2 px-4"
              >
                {running ? 'Analysing…' : 'Analyse All'}
              </button>
            </div>
          </div>
        )}
      </div>

      {/* Results table */}
      {rows.length > 0 && (
        <div className="card !p-0 overflow-hidden">
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead className="bg-gray-50 border-b border-gray-100">
                <tr>
                  {['File', 'Status', 'Disease', 'Confidence', 'Urgency', 'Note'].map(h => (
                    <th key={h} className="text-left px-4 py-3 text-xs font-semibold
                                           text-gray-500 uppercase tracking-wide">
                      {h}
                    </th>
                  ))}
                </tr>
              </thead>
              <tbody className="divide-y divide-gray-50">
                {rows.map((row, i) => {
                  const badge = STATUS_BADGE[row.status] || STATUS_BADGE.processing
                  return (
                    <tr key={i} className="hover:bg-gray-50 transition-colors">
                      <td className="px-4 py-3 text-gray-700 font-medium max-w-[160px] truncate">
                        {row.filename}
                      </td>
                      <td className="px-4 py-3">
                        <span className={`px-2.5 py-1 rounded-full text-xs font-semibold ${badge.cls}`}>
                          {badge.label}
                        </span>
                      </td>
                      <td className="px-4 py-3 text-gray-800">{row.top_disease || '—'}</td>
                      <td className="px-4 py-3 text-gray-600">{row.confidence || '—'}</td>
                      <td className="px-4 py-3">
                        {row.urgency ? (
                          <span className={`px-2.5 py-1 rounded-full text-xs font-semibold
                            ${URGENCY_PILL[row.urgency] || ''}`}>
                            {row.urgency}
                          </span>
                        ) : '—'}
                      </td>
                      <td className="px-4 py-3 text-gray-400 text-xs max-w-[200px] truncate">
                        {row.reason || row.plain_explanation || '—'}
                      </td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {done && (
        <button onClick={downloadCsv} className="btn-primary w-full justify-center">
          Download Full Results CSV
        </button>
      )}
    </div>
  )
}
