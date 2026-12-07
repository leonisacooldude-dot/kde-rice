#!/usr/bin/env python3
"""The quiz card's helper (QuizCard.qml). Questions come from your own notes in the vault.

    quiz.py next  VAULT [DONE_PATH ...]      the next note that's due (JSON)
    quiz.py grade VAULT PATH URL MODEL [ANSWER]   mark the answer (or stdin) against the note (local model, Ollama)
    quiz.py rate  VAULT PATH 1-5             save confidence + reviewed = today, and log it in today's Study log

A note is due when (days since `reviewed`) >= 1 for confidence 1-2, 3 for 3, 7 for 4, 30 for 5.
Notes whose "## My answer" is still empty are skipped; "(example)" notes only if nothing else is left.
"""
import datetime
import json
import re
import sys
import urllib.request
from pathlib import Path

GAP = {1: 1, 2: 1, 3: 3, 4: 7, 5: 30}
FOLDERS = ("Concepts", "Studies")


def parse(path):
    text = path.read_text()
    fm, body = {}, text
    if text.startswith("---\n"):
        end = text.find("\n---", 4)
        if end > 0:
            for line in text[4:end].splitlines():
                if ":" in line and not line.startswith((" ", "-")):
                    k, v = line.split(":", 1)
                    fm[k.strip()] = v.strip().strip('"').strip("'")
            body = text[end + 4:]
    sections, cur = {}, None
    for line in body.splitlines():
        m = re.match(r"^##\s+(.*)", line)
        if m:
            cur = m.group(1).strip()
            sections[cur] = []
        elif cur:
            sections[cur].append(line)
    sections = {k: "\n".join(v).strip() for k, v in sections.items()}
    return fm, sections


def filled(s):
    """Has real words, not just the template's empty "- " bullets."""
    return bool(re.sub(r"[\s\-*>•]|^\d+\.", "", s or ""))


def card(vault, path):
    fm, sec = parse(path)
    try:
        conf = max(1, min(5, int(fm.get("confidence") or 1)))
    except ValueError:
        conf = 1
    try:
        reviewed = datetime.date.fromisoformat(fm.get("reviewed", "")[:10])
    except ValueError:
        reviewed = datetime.date.min
    days = (datetime.date.today() - reviewed).days if reviewed != datetime.date.min else 9999
    extra = ["Key idea", "Example"] if path.parent.name == "Concepts" else ["Results", "Conclusion"]
    ref = "\n\n".join(f"{k}:\n{sec[k]}" for k in ["My answer"] + extra if filled(sec.get(k)))
    return {
        "path": str(path.relative_to(vault)), "title": path.stem, "kind": path.parent.name[:-1],
        "topic": re.sub(r"[\[\]]", "", fm.get("topic", "")), "question": sec.get("Question", "").strip(),
        "answer": sec.get("My answer", "").strip(), "reference": ref, "confidence": conf,
        "overdue": days / GAP[conf], "ready": filled(sec.get("My answer")) and filled(sec.get("Question")),
        "example": "(example)" in path.stem,
    }


def next_card(vault, done):
    cards = [card(vault, p) for f in FOLDERS for p in sorted((vault / f).glob("*.md"))]
    cards = [c for c in cards if c["ready"] and c["path"] not in done]
    real = [c for c in cards if not c["example"]]
    pool = real or cards
    due = [c for c in pool if c["overdue"] >= 1]
    pick = sorted(due or pool, key=lambda c: (-c["overdue"], c["confidence"]))
    if not pick:
        return {"none": True, "left": 0}
    c = pick[0]
    c["isDue"] = bool(due)
    c["left"] = len(due)
    return c


def grade(vault, rel, url, model, answer):
    c = card(vault, vault / rel)
    prompt = (
        f"Question: {c['question']}\n\n"
        f"The student's own notes (the reference answer):\n{c['reference']}\n\n"
        f"The student's answer, written from memory:\n{answer.strip() or '(blank)'}"
    )
    system = (
        "You mark a student's answer, written from memory, against their own notes. "
        "Judge the meaning, not the wording or spelling. Be encouraging but honest. Talk to them as \"you\". "
        "Only use facts from the notes, unless the notes themselves are clearly wrong (then say so). "
        'Reply with JSON only: {"verdict": "right" | "partly" | "wrong", '
        '"feedback": "one or two short sentences in British English: what they got, and what was missing or wrong", '
        '"confidence": 1-5 (how well they know it: 1 no idea, 3 mostly, 5 could teach it)}'
    )
    body = json.dumps({"model": model, "stream": False, "think": False, "format": "json",
                       "options": {"temperature": 0.2},
                       "messages": [{"role": "system", "content": system}, {"role": "user", "content": prompt}]})
    req = urllib.request.Request(url.rstrip("/") + "/api/chat", body.encode(), {"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=90) as r:
        out = json.loads(json.loads(r.read())["message"]["content"])
    v = str(out.get("verdict", "")).lower()
    return {"verdict": v if v in ("right", "partly", "wrong") else "partly",
            "feedback": str(out.get("feedback", "")).strip()[:400],
            "confidence": max(1, min(5, int(out.get("confidence") or 3)))}


def set_front(text, key, value):
    if not text.startswith("---\n"):
        return f"---\n{key}: {value}\n---\n" + text
    end = text.find("\n---", 4)
    head = text[4:end].split("\n")
    for i, line in enumerate(head):
        if line.startswith(key + ":"):
            head[i] = f"{key}: {value}"
            break
    else:
        head.append(f"{key}: {value}")
    return "---\n" + "\n".join(head) + text[end:]


def rate(vault, rel, n):
    p = vault / rel
    today = datetime.date.today().isoformat()
    t = set_front(set_front(p.read_text(), "confidence", n), "reviewed", today)
    p.write_text(t)
    # Today's Study log: a line under "## Reviewed".
    note = vault / "Study log" / f"{today}.md"
    if not note.exists():
        tpl = vault / "Templates" / "Study session.md"
        note.parent.mkdir(exist_ok=True)
        note.write_text(tpl.read_text().replace("{{date}}", today) if tpl.exists() else f"# Study session — {today}\n")
    lines = note.read_text().split("\n")
    entry = f"- [[{p.stem}]] — {n}/5 (quiz card)"
    try:
        h = next(i for i, l in enumerate(lines) if l.strip() == "## Reviewed")
    except StopIteration:
        lines += ["", "## Reviewed", entry]
    else:
        j = h + 1
        while j < len(lines) and not lines[j].startswith("## "):
            j += 1
        k = j
        while k > h + 1 and not lines[k - 1].strip():
            k -= 1
        if lines[k - 1].strip() == "-":        # the template's empty bullet
            lines[k - 1] = entry
        else:
            lines.insert(k, entry)
    note.write_text("\n".join(lines))
    return {"ok": True}


if __name__ == "__main__":
    cmd, vault = sys.argv[1], Path(sys.argv[2]).expanduser()
    try:
        if cmd == "next":
            out = next_card(vault, set(sys.argv[3:]))
        elif cmd == "grade":
            out = grade(vault, sys.argv[3], sys.argv[4], sys.argv[5], sys.argv[6] if len(sys.argv) > 6 else sys.stdin.read())
        elif cmd == "rate":
            out = rate(vault, sys.argv[3], int(sys.argv[4]))
        else:
            out = {"error": f"unknown command {cmd}"}
    except Exception as e:
        out = {"error": f"{type(e).__name__}: {e}"[:200]}
    print(json.dumps(out))
