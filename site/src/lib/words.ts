/** A number never leaves its word, a flag never leaves its command, and Wi-Fi is one word: the line does not break there. */
const WORD_THEN_NUMBER = /\b([Cc]onsoles?|[Dd]igits|tmux) (?=\d)/g
const NUMBER_THEN_WORD = /(\d) (?=(?:columns|consoles|terminals|MB|KB)\b)/g
const FLAG = / --(?=[a-z])/g
const TIE = '\u00a0'
// A word joiner after each hyphen: a line may break after a hyphen too.
const TIED_FLAG = `${TIE}-\u2060-\u2060`

export const tie = (text: string) =>
  text.replace(WORD_THEN_NUMBER, `$1${TIE}`).replace(NUMBER_THEN_WORD, `$1${TIE}`).replace(FLAG, TIED_FLAG).replaceAll('Wi-Fi', 'Wi-\u2060Fi')
