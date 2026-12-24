/** Copy buttons. The old route is for pages served without https. */
const SHOWN_MS = 1600

function copyFromField(text: string) {
  const field = document.createElement('textarea')
  field.value = text
  field.style.position = 'fixed'
  field.style.opacity = '0'
  document.body.append(field)
  field.select()
  const copied = document.execCommand('copy')
  field.remove()
  return copied
}

async function copy(text: string) {
  if (!navigator.clipboard) return copyFromField(text)
  return navigator.clipboard.writeText(text).then(
    () => true,
    () => copyFromField(text),
  )
}

for (const button of document.querySelectorAll<HTMLButtonElement>('[data-copy]')) {
  const label = button.querySelector('[data-label]')!
  const usual = label.textContent
  button.addEventListener('click', async () => {
    const copied = await copy(button.dataset.copy!)
    button.focus()
    label.textContent = copied ? 'Copied' : 'Select it'
    button.toggleAttribute('data-done', copied)
    window.setTimeout(() => {
      label.textContent = usual
      button.removeAttribute('data-done')
    }, SHOWN_MS)
  })
}
