/** The recordings as separate files: a page loads the one that fits its width. */
import type { APIRoute } from 'astro'
import screensNarrow from '../data/screens-48.json'
import screensWide from '../data/screens-80.json'
import stageNarrow from '../data/stage-48.json'
import stageWide from '../data/stage-120.json'

const RECORDINGS = { screens: [screensWide, screensNarrow], stage: [stageWide, stageNarrow] }

export const getStaticPaths = () =>
  Object.entries(RECORDINGS).flatMap(([name, recordings]) =>
    recordings.map((recording) => ({ params: { name, cols: String(recording.cols) }, props: { recording } })),
  )

export const GET: APIRoute = ({ props }) => new Response(JSON.stringify(props.recording))
