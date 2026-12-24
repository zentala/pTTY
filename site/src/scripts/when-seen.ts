/** Calls `act` once, as soon as this share of the element is in view. */
export function whenSeen(element: Element, share: number, act: () => void) {
  const seen = new IntersectionObserver(
    ([entry]) => {
      if (!entry!.isIntersecting) return
      seen.disconnect()
      act()
    },
    { threshold: share },
  )
  seen.observe(element)
}
