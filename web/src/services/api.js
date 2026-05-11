import axios from 'axios'

const BASE = import.meta.env.VITE_API_URL || '/api'

const client = axios.create({ baseURL: BASE, timeout: 90_000 })

export async function analyzeImage(imageFile, patientMeta = {}) {
  const form = new FormData()
  form.append('image', imageFile)
  if (patientMeta.age)     form.append('age', patientMeta.age)
  if (patientMeta.gender)  form.append('gender', patientMeta.gender)
  if (patientMeta.skinTone) form.append('skin_tone', patientMeta.skinTone)
  if (patientMeta.symptoms) form.append('additional_symptoms', patientMeta.symptoms)
  if (patientMeta.clinicName) form.append('clinic_name', patientMeta.clinicName)

  const { data } = await client.post('/analyze', form, {
    headers: { 'Content-Type': 'multipart/form-data' },
  })
  return data
}

export async function generateReport(analysisResult, advisory, patientMeta, imageFile) {
  const form = new FormData()
  form.append('analysis_json', JSON.stringify(analysisResult))
  form.append('advisory_json', JSON.stringify(advisory))
  if (patientMeta) form.append('patient_meta_json', JSON.stringify(patientMeta))
  if (imageFile)   form.append('image', imageFile)

  const { data } = await client.post('/report', form, {
    headers: { 'Content-Type': 'multipart/form-data' },
    responseType: 'blob',
  })
  return data
}

export async function getDiseases() {
  const { data } = await client.get('/diseases')
  return data
}
