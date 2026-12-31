"""Builds ../_dist/KeepAlive-v<version>.zip with only the files a player needs, listed by the TOC."""
import pathlib, re, zipfile
addon = pathlib.Path(__file__).resolve().parents[2]
toc = (addon / 'KeepAlive.toc').read_text(encoding='utf-8')
version = re.search(r'^## Version: *(\S+)', toc, re.M).group(1)
files = ['KeepAlive.toc'] + re.findall(r'^(\w+\.lua)\s*$', toc, re.M) + ['CHANGELOG.md', 'LICENSE']
missing = {p.name for p in addon.glob('*.lua')} - set(files)
assert not missing, f'not in the TOC: {missing}'
assert f'## v{version}\n' in (addon / 'CHANGELOG.md').read_text(encoding='utf-8'), 'no changelog for this version'
target = addon.parent / '_dist' / f'KeepAlive-v{version}.zip'
with zipfile.ZipFile(target, 'w', zipfile.ZIP_DEFLATED) as z:
    for f in files: z.write(addon / f, 'KeepAlive/' + f)
print(target, len(files), 'files', target.stat().st_size // 1024, 'KB')
