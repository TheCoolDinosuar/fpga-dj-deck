from math import gcd

with open("ratios.mem", "w") as f:
    for speed in range(1, 33):
        g = gcd(8, speed)

        L = 8 // g
        M = speed // g

        packed = (L << 5) | M

        f.write(f"{packed:03x}\n")
