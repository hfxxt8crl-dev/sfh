import sys, os, time, subprocess, wave
import numpy as np
sys.path.insert(0, os.path.dirname(__file__)); import compose
root = sys.argv[1]; names = sys.argv[2:] or list(compose.TRACKS)
out = f"{root}/assets/music"; os.makedirs(out, exist_ok=True)
for n in names:
    t0 = time.time(); x = compose.TRACKS[n](); wav = f"/tmp/{n}.wav"
    with wave.open(wav, "wb") as w: w.setnchannels(2); w.setsampwidth(2); w.setframerate(44100); w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", wav, "-c:a", "aac", "-b:a", "112k", f"{out}/{n}.m4a"], check=True)
    print(f"{n}: {len(x)/44100:.1f}s peak={np.abs(x).max():.2f} rms={np.sqrt((x**2).mean()):.3f} render={time.time()-t0:.0f}s size={os.path.getsize(out+'/'+n+'.m4a')//1024}KB", flush=True)
