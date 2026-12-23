"""Turn the output of `tmux capture-pane -e` into HTML, one string per row.

A colour becomes a class: f39 is foreground colour 39, b214 background 214. The
page defines the ones that occur (src/styles/terminal.css).
"""
import html
import re

SEQUENCE = re.compile(r"\x1b\[([0-9;:]*)m|\x1b[()][A-Z0-9]|[\x0e\x0f]")
VISIBLE_SPACE = re.compile(r"\bb[0-9a-f]{1,6}\b|reverse")
PLAIN = {"f": None, "b": None, "bold": False, "dim": False, "reverse": False}


def apply(style, codes):
    """Return the style after one SGR sequence."""
    style, codes = dict(style), [int(c or 0) for c in re.split("[;:]", codes)]
    while codes:
        code = codes.pop(0)
        if code == 0:
            style = dict(PLAIN)
        elif code in (1, 2, 7):
            style[{1: "bold", 2: "dim", 7: "reverse"}[code]] = True
        elif code == 22:
            style["bold"] = style["dim"] = False
        elif code == 27:
            style["reverse"] = False
        elif code in (38, 48) and codes[:1] == [5]:
            style["f" if code == 38 else "b"] = codes[1]
            codes = codes[2:]
        elif code in (38, 48) and codes[:1] == [2]:
            style["f" if code == 38 else "b"] = "%02x%02x%02x" % tuple(codes[1:4])
            codes = codes[4:]
        elif code in (39, 49):
            style["f" if code == 39 else "b"] = None
        elif 30 <= code <= 37 or 90 <= code <= 97:
            style["f"] = code - 30 if code < 90 else code - 82
        elif 40 <= code <= 47 or 100 <= code <= 107:
            style["b"] = code - 40 if code < 100 else code - 92
    return style


def classes(style):
    names = [f"{key}{style[key]}" for key in ("f", "b") if style[key] is not None]
    return " ".join(names + [key for key in ("bold", "dim", "reverse") if style[key]])


def to_html_lines(raw, rows):
    """Colours carry over from row to row, so rows are read in order."""
    style, result = dict(PLAIN), []
    for line in (raw.split("\n") + [""] * rows)[:rows]:
        parts, position = [], 0
        for match in [*SEQUENCE.finditer(line), None]:
            text = line[position:match.start() if match else None]
            if text:
                name = classes(style)
                if parts and parts[-1][0] == name:
                    parts[-1][1] += text
                else:
                    parts.append([name, text])
            if match:
                style = apply(style, match[1]) if match[1] is not None else style
                position = match.end()
        while parts and not VISIBLE_SPACE.search(parts[-1][0]):
            parts[-1][1] = parts[-1][1].rstrip()
            if parts[-1][1]:
                break
            parts.pop()
        result.append("".join(
            f'<i class="{name}">{html.escape(text, quote=False)}</i>' if name.strip() else html.escape(text, quote=False)
            for name, text in parts))
    return result
