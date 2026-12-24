/** The five pages, for search engines. */
import type { APIRoute } from 'astro'
import { PAGES } from '../lib/links'

export const GET: APIRoute = ({ site }) => {
  const urls = ['/', ...PAGES.map(({ href }) => href)].map((path) => `<url><loc>${new URL(path, site)}</loc></url>`)
  const xml = `<?xml version="1.0" encoding="UTF-8"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">${urls.join('')}</urlset>`
  return new Response(xml, { headers: { 'Content-Type': 'application/xml' } })
}
