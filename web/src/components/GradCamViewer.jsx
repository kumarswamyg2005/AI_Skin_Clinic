import { useState } from 'react'

export default function GradCamViewer({ originalUrl, gradcamB64 }) {
  const [showOverlay, setShowOverlay] = useState(true)
  const gradcamUrl = gradcamB64 ? `data:image/jpeg;base64,${gradcamB64}` : null

  return (
    <div className="space-y-3">
      <div className="flex items-center justify-between">
        <h3 className="font-semibold text-gray-800">Photo Analysis</h3>
        {gradcamUrl && (
          <button
            onClick={() => setShowOverlay(v => !v)}
            className="text-xs text-brand-500 hover:text-brand-600 font-medium transition-colors"
          >
            {showOverlay ? 'Hide' : 'Show'} AI Focus Map
          </button>
        )}
      </div>

      <div className={`grid gap-3 ${gradcamUrl ? 'grid-cols-2' : 'grid-cols-1'}`}>
        {/* Original */}
        <div className="space-y-1.5">
          <img
            src={originalUrl}
            alt="Original skin photo"
            className="w-full h-52 object-cover rounded-xl border border-gray-100"
          />
          <p className="text-xs text-center text-gray-400 font-medium">Original Photo</p>
        </div>

        {/* Grad-CAM */}
        {gradcamUrl && showOverlay && (
          <div className="space-y-1.5">
            <img
              src={gradcamUrl}
              alt="Grad-CAM heatmap"
              className="w-full h-52 object-cover rounded-xl border border-gray-100"
            />
            <p className="text-xs text-center text-gray-400 font-medium">
              AI Focus Map <span className="text-gray-300">(red = high attention)</span>
            </p>
          </div>
        )}

        {gradcamUrl && !showOverlay && (
          <div className="flex items-center justify-center h-52 bg-gray-50 rounded-xl
                          border border-dashed border-gray-200">
            <p className="text-sm text-gray-400">AI focus map hidden</p>
          </div>
        )}

        {!gradcamUrl && (
          <div className="flex flex-col items-center justify-center h-52 bg-gray-50
                          rounded-xl border border-dashed border-gray-200">
            <p className="text-sm font-medium text-gray-500">Focus map unavailable</p>
            <p className="text-xs text-gray-400 mt-1">Could not generate for this image</p>
          </div>
        )}
      </div>
    </div>
  )
}
