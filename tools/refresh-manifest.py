"""Regenerate payload SHA-256 manifest after a local build."""
import hashlib, json
from pathlib import Path
root=Path(__file__).resolve().parents[1]
manifest=root/'release.json'
r=json.loads(manifest.read_text())
r['files']={p.relative_to(root/'payload').as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted((root/'payload').rglob('*')) if p.is_file()}
r['asi_sha256']=r['files']['BetterVitals.asi']
manifest.write_text(json.dumps(r,indent=2)+'\n')
