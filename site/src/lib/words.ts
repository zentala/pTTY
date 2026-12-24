/** A number never leaves its word: the space between the two does not break. */
const WORD_THEN_NUMBER = /\b([Cc]onsoles?|[Dd]igits|tmux) (?=\d)/g
const NUMBER_THEN_WORD = /(\d) (?=(?:columns|consoles|terminals|MB|KB)\b)/g
const TIE = '\u00a0'

export const tie = (text: string) => text.replace(WORD_THEN_NUMBER, `$1${TIE}`).replace(NUMBER_THEN_WORD, `$1${TIE}`)
