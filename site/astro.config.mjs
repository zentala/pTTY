import { defineConfig } from 'astro/config'

export default defineConfig({
  site: 'https://ptty.labs.zentala.agency',
  // Styles are inline in every page: nothing can paint before they are there.
  build: { inlineStylesheets: 'always' },
  trailingSlash: 'always',
  // The default drops the space between a word and a link on the next line.
  compressHTML: true,
  devToolbar: { enabled: false },
})
