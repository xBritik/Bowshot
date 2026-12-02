#!/usr/bin/env python3
"""ballast.py GB [SECONDS] [SWAP_LIMIT_MB]: holds GB gigabytes of memory so a Mac with more memory behaves, for a test, like one with less.

The memory is filled with random bytes (macOS cannot compress them) and read again every two seconds so that it stays in use. It lets go of everything and exits when
  - SECONDS have passed (default 3600),
  - the memory-pressure level reaches 4 (critical),
  - the swap in use grows by more than SWAP_LIMIT_MB since the start (default 12000),
  - the file /tmp/ballast.stop exists.
It is a stand-in, not an 8 GB Mac: it reproduces the memory pressure and the swap, not the CPU, the GPU or the SSD of a smaller Mac, and the apps already open count as part of the load.
"""
import mmap
import os
import re
import subprocess
import sys
import time

gb = float(sys.argv[1])
seconds = float(sys.argv[2]) if len(sys.argv) > 2 else 3600
swap_limit = float(sys.argv[3]) if len(sys.argv) > 3 else 12000
STOP = '/tmp/ballast.stop'
PAGE = 16384


def sysctl(name):
    return subprocess.run(['sysctl', '-n', name], capture_output=True, text=True).stdout.strip()


def swap_used_mb():
    m = re.search(r'used = ([0-9.]+)M', sysctl('vm.swapusage'))
    return float(m.group(1)) if m else 0.0


if os.path.exists(STOP): os.remove(STOP)
n = int(gb * 2 ** 30)
swap0 = swap_used_mb()
m = mmap.mmap(-1, n)
chunk = 64 << 20
for off in range(0, n, chunk):
    m[off:off + chunk] = os.urandom(min(chunk, n - off))
print(f'ballast: holding {gb:g} GB, swap {swap0:.0f} MB at the start', flush=True)
t0 = time.time()
reason = 'time is up'
while True:
    if time.time() - t0 >= seconds: break
    if os.path.exists(STOP): reason = 'stop file'; break
    if sysctl('kern.memorystatus_vm_pressure_level') == '4': reason = 'critical memory pressure'; break
    if swap_used_mb() - swap0 > swap_limit: reason = f'swap grew by more than {swap_limit:.0f} MB'; break
    s = 0
    for i in range(0, n, PAGE): s ^= m[i]
    time.sleep(2)
print(f'ballast: released after {time.time() - t0:.0f} s ({reason}), swap {swap_used_mb():.0f} MB', flush=True)
