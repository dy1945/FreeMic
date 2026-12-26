# Side by side: old and new, idle, then after the connect card has played.
import ctypes, subprocess, time, sys
lib=ctypes.CDLL(None)
class TB(ctypes.Structure): _fields_=[('n',ctypes.c_uint32),('d',ctypes.c_uint32)]
tb=TB(); lib.mach_timebase_info(ctypes.byref(tb))
class RU(ctypes.Structure): _fields_=[('uuid',ctypes.c_uint8*16)]+[(k,ctypes.c_uint64) for k in ('user','system','idle_wk','int_wk','pageins','wired','resident','footprint','start','exit')]
def ru(p):
    r=RU(); assert lib.proc_pid_rusage(p,0,ctypes.byref(r))==0,'process gone'
    return r
def cpu(a,b): return (b.user+b.system-a.user-a.system)*tb.n/tb.d/1e6
procs={}
for label,app in (('old','old/FreeMic.app'),('new','FreeMic.app')):
    for mode,args in (('idle',[]),('card',['--demo-card'])):
        procs[label,mode]=subprocess.Popen([app+'/Contents/MacOS/FreeMic']+args)
time.sleep(18)
a={k:ru(p.pid) for k,p in procs.items()}; W=60
time.sleep(W)
for k,p in procs.items():
    b=ru(p.pid)
    print(f"PERF {k[0]} {k[1]}: cpu {cpu(a[k],b):.1f} ms in {W}s = {cpu(a[k],b)/W/10:.4f}% | wakeups idle {b.idle_wk-a[k].idle_wk} int {b.int_wk-a[k].int_wk} | footprint {b.footprint/1e6:.1f} MB resident {b.resident/1e6:.0f} MB | total cpu since launch {(b.user+b.system)*tb.n/tb.d/1e6:.0f} ms",flush=True)
t=time.time(); u=subprocess.run(['/usr/bin/time','-l','/usr/sbin/system_profiler','SPBluetoothDataType','-json'],capture_output=True,text=True)
print('PERF system_profiler',u.stderr.split('\n')[0])
for p in procs.values(): p.terminate()
