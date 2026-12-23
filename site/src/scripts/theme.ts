/** The switch in the header. The first paint is handled by the inline script in Page.astro. */
const KEY = 'theme'
const root = document.documentElement
const buttons = document.querySelectorAll<HTMLButtonElement>('[data-theme-set]')

function show(theme: string) {
  for (const button of buttons) button.setAttribute('aria-pressed', String(button.dataset.themeSet === theme))
}

function set(theme: string) {
  if (theme === 'system') delete root.dataset.theme
  else root.dataset.theme = theme
  try {
    if (theme === 'system') localStorage.removeItem(KEY)
    else localStorage.setItem(KEY, theme)
  } catch {
    // Private windows may refuse storage: the choice then lasts for this page.
  }
  show(theme)
}

for (const button of buttons) button.addEventListener('click', () => set(button.dataset.themeSet!))
show(root.dataset.theme ?? 'system')
