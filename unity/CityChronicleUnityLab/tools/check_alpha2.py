"""Audit recorded HTML using its raw intervals, independently of Unity."""
import math
import re
import sys
from pathlib import Path


def audit(html):
    if "data-complete='yes'" not in html:
        raise ValueError("Incomplete run")
    expected = int(re.search(r"Игровых интервалов: (\d+)", html)[1])
    seconds = float(re.search(r"План: ([\d.]+)", html)[1])
    raw = html.split("<pre id='frames'>phase,ms\n", 1)[1].split("</pre>", 1)[0]
    times = []
    for line in raw.splitlines():
        phase, ms = line.split(",")
        value = float(ms)
        if not phase.isdecimal() or not math.isfinite(value) or value <= 0:
            raise ValueError("Invalid sample")
        times.append(value)
    elapsed = math.fsum(times)/1000
    tolerance = len(times)*0.00000000051
    if len(times) != expected or elapsed+tolerance < seconds or elapsed-times[-1]/1000 >= seconds+tolerance:
        raise ValueError("Coverage mismatch")
    times.sort()
    n = math.ceil(expected/100)
    low = n*1000/math.fsum(times[-n:])
    p99 = times[math.ceil(expected*.99)-1]
    stalls = sum(x > 100 for x in times)
    return dict(frames=expected, seconds=round(elapsed, 4), fps=round(expected/elapsed, 3),
                low1=round(low, 3), p99=round(p99, 3), over100=stalls,
                secondary_targets=low >= 35 and p99 <= 30 and stalls == 0)


if __name__ == "__main__":
    for name in sys.argv[1:]:
        print(name, audit(Path(name).read_text(encoding="utf8")))
