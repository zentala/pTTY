import { defineConfig } from 'astro/config'

export default defineConfig({
  site: 'https://ptty.labs.zentala.agency',
  build: { inlineStylesheets: 'always' },
  // The default drops the space between a word and a link on the next line.
  compressHTML: true,
  devToolbar: { enabled: false },
})
