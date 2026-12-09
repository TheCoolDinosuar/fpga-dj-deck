import numpy as np
from scipy.signal import firwin
from math import gcd

with open("coefficients.mem", "w") as f:
    for speed in range(1, 33):
        g = gcd(8, speed)
        L = 8 // g
        M = speed // g

        if L == 1 and M == 1:
            coeffs = np.zeros(63)
            coeffs[31] = 1
        else:
            coeffs = firwin(63, 1 / max(L, M))
            coeffs *= L

        fixed = np.clip(
            np.round(coeffs * 32768),
            -32768, 32767
        ).astype(int)

        for c in fixed:
            f.write(f"{c & 0xffff:04x}\n")
        f.write("0000\n")