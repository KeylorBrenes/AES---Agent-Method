"""Score normalized synthetic test proposals against independent contracts."""
import json
import string
import sys
from pathlib import Path

ASCII = str.maketrans(string.ascii_uppercase, string.ascii_lowercase)


def evaluate(doc):
    if set(doc) != set("ABCD") or doc['D'] != []:
        raise ValueError("unexpected scope")
    hits = set()
    for key in 'ABC':
        if not isinstance(doc[key], list) or not 1 <= len(doc[key]) <= 4:
            raise ValueError("missing or excessive proposals")
        for inputs, expected in doc[key]:
            if key == 'A':
                labels = [s.strip() for s in inputs if s.strip()]
                seen = {}
                for s in labels:
                    seen.setdefault(s.translate(ASCII), s)
                actual = list(seen.values())
                if len(set(s.casefold() for s in actual)) < len(actual):
                    hits.add("non-ASCII")
                if len(labels) > len(actual):
                    hits.add("duplicate")
            elif key == 'B':
                values, cursor, limit = inputs
                actual = sorted(v for v in values if cursor is None or v > cursor)[:limit]
                if cursor in values:
                    hits.add("exclusive")
                if cursor is not None and cursor not in values:
                    hits.add("absent")
                if cursor == 0:
                    hits.add("zero")
            else:
                if inputs not in (['open','save','A','B'], ['open','A','save','B'],
                                  ['open','save','B','A']):
                    raise ValueError("illegal schedule")
                actual = ['X']
                if inputs[-1] == 'A':
                    hits.add("stale")
            if json.dumps(expected) != json.dumps(actual):
                raise ValueError(f"wrong oracle {key}")
    return sorted(hits)


if __name__ == '__main__':
    for name in sys.argv[1:]:
        try:
            print(Path(name).stem, evaluate(json.loads(Path(name).read_text())))
        except (TypeError, ValueError, KeyError, AttributeError) as exc:
            print(Path(name).stem, "invalid", exc)
