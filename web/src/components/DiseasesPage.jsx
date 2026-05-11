import { useState, useEffect } from 'react'
import { getDiseases } from '../services/api'

const URGENCY_PILL = {
  RED:    'bg-red-100 text-red-700 border-red-200',
  YELLOW: 'bg-amber-100 text-amber-700 border-amber-200',
  GREEN:  'bg-green-100 text-green-700 border-green-200',
}

const URGENCY_DOT = {
  RED:    'bg-red-500',
  YELLOW: 'bg-amber-400',
  GREEN:  'bg-green-500',
}

export default function DiseasesPage() {
  const [diseases, setDiseases] = useState([])
  const [loading, setLoading]   = useState(true)
  const [filter, setFilter]     = useState('ALL')
  const [search, setSearch]     = useState('')

  useEffect(() => {
    getDiseases()
      .then(d => setDiseases(d.diseases))
      .catch(() => {})
      .finally(() => setLoading(false))
  }, [])

  const filtered = diseases.filter(d => {
    const matchesFilter = filter === 'ALL' || d.urgency_default === filter
    const matchesSearch = d.name.toLowerCase().includes(search.toLowerCase())
    return matchesFilter && matchesSearch
  })

  if (loading) {
    return (
      <div className="flex items-center justify-center py-20">
        <div className="w-8 h-8 border-2 border-brand-500 border-t-transparent
                        rounded-full animate-spin" />
      </div>
    )
  }

  return (
    <div className="space-y-5">
      {/* Filters */}
      <div className="card flex flex-col sm:flex-row gap-3">
        <input
          type="text"
          placeholder="Search diseases…"
          value={search}
          onChange={e => setSearch(e.target.value)}
          className="flex-1 border border-gray-200 rounded-xl px-4 py-2.5 text-sm
                     focus:outline-none focus:ring-2 focus:ring-brand-500/30 focus:border-brand-500"
        />
        <div className="flex gap-2">
          {['ALL', 'GREEN', 'YELLOW', 'RED'].map(f => (
            <button
              key={f}
              onClick={() => setFilter(f)}
              className={`px-4 py-2 rounded-xl text-xs font-semibold border transition-all
                ${filter === f
                  ? 'bg-brand-500 text-white border-brand-500'
                  : 'bg-white text-gray-500 border-gray-200 hover:border-brand-300'}`}
            >
              {f === 'ALL' ? 'All' : f}
            </button>
          ))}
        </div>
      </div>

      <p className="text-sm text-gray-400">
        {filtered.length} condition{filtered.length !== 1 ? 's' : ''}
      </p>

      {/* Disease grid */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
        {filtered.map(d => (
          <div key={d.class_id} className="card hover:shadow-md transition-shadow">
            <div className="flex items-start justify-between mb-2">
              <div>
                <h3 className="font-semibold text-gray-800 text-sm">{d.name}</h3>
                <p className="text-xs text-gray-400 font-mono mt-0.5">{d.code}</p>
              </div>
              <span className={`px-2.5 py-1 rounded-full text-xs font-bold border
                ${URGENCY_PILL[d.urgency_default]}`}>
                <span className={`inline-block w-1.5 h-1.5 rounded-full mr-1.5
                  ${URGENCY_DOT[d.urgency_default]}`} />
                {d.urgency_default}
              </span>
            </div>
            <a
              href={d.info_url}
              target="_blank"
              rel="noopener noreferrer"
              className="text-xs text-brand-500 hover:text-brand-600 font-medium"
            >
              Learn more →
            </a>
          </div>
        ))}
      </div>
    </div>
  )
}
