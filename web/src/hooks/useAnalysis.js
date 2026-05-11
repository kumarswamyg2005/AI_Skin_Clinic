import { useState, useCallback } from 'react'
import toast from 'react-hot-toast'
import { analyzeImage, generateReport } from '../services/api'

export function useAnalysis() {
  const [state, setState] = useState({
    status: 'idle',      // idle | analyzing | done | error
    result: null,
    advisory: null,
    patientMeta: null,
    imageFile: null,
    imageUrl: null,
    error: null,
  })

  const analyze = useCallback(async (imageFile, patientMeta) => {
    const imageUrl = URL.createObjectURL(imageFile)
    setState(s => ({ ...s, status: 'analyzing', error: null, imageFile, imageUrl, patientMeta }))

    try {
      const data = await analyzeImage(imageFile, patientMeta)
      setState(s => ({
        ...s,
        status: 'done',
        result: data.analysis,
        advisory: data.advisory,
      }))
    } catch (err) {
      const msg = err.response?.data?.detail?.message || err.message || 'Analysis failed'
      toast.error(msg)
      setState(s => ({ ...s, status: 'error', error: msg }))
    }
  }, [])

  const downloadReport = useCallback(async () => {
    if (!state.result) return
    const toastId = toast.loading('Generating PDF report...')
    try {
      const blob = await generateReport(
        state.result,
        state.advisory,
        state.patientMeta,
        state.imageFile,
      )
      const url = URL.createObjectURL(blob)
      const a = document.createElement('a')
      a.href = url
      a.download = `skin_report_${state.result.top_prediction?.code || 'result'}_${Date.now()}.pdf`
      a.click()
      URL.revokeObjectURL(url)
      toast.success('Report downloaded!', { id: toastId })
    } catch (err) {
      toast.error('Report generation failed', { id: toastId })
    }
  }, [state])

  const reset = useCallback(() => {
    if (state.imageUrl) URL.revokeObjectURL(state.imageUrl)
    setState({ status: 'idle', result: null, advisory: null, patientMeta: null,
               imageFile: null, imageUrl: null, error: null })
  }, [state.imageUrl])

  return { ...state, analyze, downloadReport, reset }
}
