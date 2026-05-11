export default function DisclaimerBanner() {
  return (
    <div className="bg-red-50 border-l-4 border-red-500 rounded-xl px-5 py-3 flex items-start gap-3">
      <span className="text-red-600 font-bold text-sm shrink-0 mt-0.5">!</span>
      <p className="text-red-800 text-sm font-medium">
        <span className="font-bold">IMPORTANT:</span> This tool assists health workers —
        it does <span className="font-bold">NOT</span> replace a doctor. Always refer to a
        qualified physician for diagnosis and treatment.
      </p>
    </div>
  )
}
