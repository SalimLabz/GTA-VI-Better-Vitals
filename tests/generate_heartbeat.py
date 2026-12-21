"""Approved real double heartbeat, with loudness processing limited to each impact.
Input: Human heart beating at 61 bpm (Cc-by-3.0).ogg, Benboncan, CC BY 3.0.
See AUDIO-CREDITS.txt. Requires ffmpeg, numpy and scipy.
Usage: python tests/generate_heartbeat.py /path/to/original.ogg
"""
import sys, subprocess
from pathlib import Path
import numpy as np
from scipy.signal import butter,sosfiltfilt,find_peaks
from scipy.ndimage import gaussian_filter1d,maximum_filter1d
from scipy.io.wavfile import write
root=Path(__file__).resolve().parents[1]
fs=44100
raw=subprocess.check_output(['ffmpeg','-v','error','-i',sys.argv[1],'-f','s16le','-ac','1','-ar',str(fs),'-'])
recording=np.frombuffer(raw,dtype='<i2').astype(float)/32768
b=sosfiltfilt(butter(2,[38,500],fs=fs,btype='bandpass',output='sos'),recording)
b+=.9*sosfiltfilt(butter(2,[110,350],fs=fs,btype='bandpass',output='sos'),b)
def cut(a,z,peak):
    y=b[round(a*fs):round(z*fs)].copy()
    n=round(.018*fs); y[:n]*=np.sin(np.linspace(0,np.pi/2,n))**2
    n=round(.055*fs); y[-n:]*=np.cos(np.linspace(0,np.pi/2,n))**2
    return y*peak/max(abs(y))
first=cut(1.025,1.190,.92); second=cut(1.385,1.520,.76)
base=np.zeros(round(.60*fs)); base[:len(first)]=first
k=round(.24*fs); base[k:k+len(second)]=second
def amplify(z,cap):
    env=gaussian_filter1d(maximum_filter1d(abs(z),size=round(.018*fs)),sigma=round(.004*fs))
    gain=np.minimum(3.0,.92/np.maximum(env,.18))
    gain=1+(gain-1)*np.clip((env-.06)/.15,0,1)
    z=z*gain
    # Soft limiter, only within the two already isolated sounds.
    z=np.tanh(1.3*z/max(abs(z)))
    return z*cap/max(abs(z))
pulse=np.zeros_like(base)
pulse[:len(first)]=amplify(first,.96)
pulse[k:k+len(second)]=amplify(second,.88)
assert not pulse[len(first):k].any()
assert not pulse[k+len(second):].any()
n=round(.01*fs); v=np.sqrt(np.mean(pulse[:len(pulse)//n*n].reshape(-1,n)**2,axis=1))
p,_=find_peaks(v,distance=10,prominence=max(v)*.12)
assert len(p)==2, f'unexpected peaks: {p}'
print('two peaks:',[round(i*n/fs,3) for i in p], 'RMS gain dB:',round(20*np.log10(np.linalg.norm(pulse)/np.linalg.norm(base)),2))
def pcm(path,x):write(str(path),fs,np.int16(np.clip(x,-1,1)*32767))
pcm(root/'scripts/bettervitals/heartbeat.wav',pulse)
preview=np.zeros(round(5.5*fs))
t=np.arange(len(pulse))/fs
for onset in (0,1.2,2.4,3.6,4.8):
    offset=round(onset*fs); n=min(len(pulse),len(preview)-offset)
    fade=np.clip((onset+t[:n]-3.2)/2,0,1)
    preview[offset:offset+n]+=pulse[:n]*(1-fade*fade*(3-2*fade))
pcm(root.parent/'tmp/real-heart/preview.wav',preview)
