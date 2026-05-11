export default function Header({ activeTab, onTabChange }) {
  const tabs = [
    { id: 'analyze',  label: 'Analyse' },
    { id: 'batch',    label: 'Batch Mode' },
    { id: 'diseases', label: 'Disease Info' },
  ]

  return (
    <header className="bg-white border-b border-gray-100 sticky top-0 z-50 shadow-sm">
      <div className="max-w-6xl mx-auto px-6 py-4 flex items-center justify-between">

        {/* Text-based logo — no generic icons */}
        <div className="flex items-center gap-3">
          <div className="bg-brand-500 text-white w-9 h-9 rounded-xl flex items-center
                          justify-center font-bold text-base select-none">
            S
          </div>
          <div>
            <h1 className="font-bold text-base text-gray-900 leading-none tracking-tight">
              Skin Clinic <span className="text-brand-500">AI</span>
            </h1>
            <p className="text-xs text-gray-400 mt-0.5">Rural Health Detection System</p>
          </div>
        </div>

        {/* Tab nav */}
        <nav className="flex gap-1 bg-gray-100 p-1 rounded-xl">
          {tabs.map(tab => (
            <button
              key={tab.id}
              onClick={() => onTabChange(tab.id)}
              className={`px-4 py-1.5 rounded-lg text-sm font-medium transition-all duration-200 ${
                activeTab === tab.id
                  ? 'bg-white text-brand-500 shadow-sm'
                  : 'text-gray-500 hover:text-gray-700'
              }`}
            >
              {tab.label}
            </button>
          ))}
        </nav>
      </div>
    </header>
  )
}
