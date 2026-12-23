/** The recordings as separate files: the page loads the one that fits its width. */
import type { APIRoute } from 'astro'
import narrow from '../data/screens-48.json'
import wide from '../data/screens-80.json'

export const getStaticPaths = () =>
  [wide, narrow].map((recording) => ({ params: { cols: String(recording.cols) }, props: { recording } }))

export const GET: APIRoute = ({ props }) => new Response(JSON.stringify(props.recording))
