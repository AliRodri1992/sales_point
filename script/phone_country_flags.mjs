import { existsSync } from "node:fs"
import intlTelInput from "intl-tel-input"
import plugin from "tailwindcss/plugin"

export default plugin(({ addBase }) => {
  const rules = {}
  for (const { iso2 } of intlTelInput.getAllCountries()) {
    const asset = new URL(`../app/assets/images/flags/${iso2}.svg`, import.meta.url)
    if (!existsSync(asset)) throw new Error(`Missing telephone country flag: ${iso2}`)
    rules[`.iti__${iso2}`] = { "--delta-phone-flag": `url("/flags/${iso2}.svg")` }
  }
  addBase(rules)
})
