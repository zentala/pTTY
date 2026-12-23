/** The recordings as separate files: a page loads the one that fits its width. */
import type { APIRoute } from 'astro'
import { SCREENS, STAGE } from '../lib/recordings'

const RECORDINGS = { screens: Object.values(SCREENS), stage: Object.values(STAGE) }

export const getStaticPaths = () =>
  Object.entries(RECORDINGS).flatMap(([name, recordings]) =>
    recordings.map((recording) => ({ params: { name, cols: String(recording.cols) }, props: { recording } })),
  )

export const GET: APIRoute = ({ props }) => new Response(JSON.stringify(props.recording))
