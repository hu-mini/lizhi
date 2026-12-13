"""Build the Windows x64 portable player with an existing local library."""
import argparse
import base64
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
from zipfile import ZipFile, ZIP_DEFLATED

SOURCE = Path(__file__).resolve().parent
ELECTRON_SHA256 = '911cf1d9f6f0af55971f53a3e316b5c22706eaba6c54095f976446932c3cfd82'


def render(index):
    source = index.read_text(encoding='utf-8-sig')
    template = (SOURCE / 'player.html').read_text(encoding='utf-8')
    tracks, lyrics = [
        json.loads(re.search(r'^const ' + key + r'=(.*);$', source, re.M)[1])
        for key in ('data', 'lyricData')
    ]
    if not tracks or len(tracks) != len(lyrics):
        raise ValueError('曲目与歌词条目数量不匹配')
    ids = [i for i, row in enumerate(tracks) if row[2] != '青春']
    original = tracks
    tracks = [tracks[i] for i in ids]
    lyrics = [lyrics[i] for i in ids]
    covers = {}
    for row in original:
        relative = Path(row[9])
        if relative.is_absolute() or '..' in relative.parts or (row[2] != "青春" and not (index.parent / relative).is_file()):
            raise ValueError(f'找不到曲库内的文件 {relative}')
        cover = (relative.parent / 'cover.jpg').as_posix()
        if cover not in covers and (index.parent / cover).is_file():
            covers[cover] = base64.b64encode((index.parent / cover).read_bytes()).decode()
    for key, value in [('data', tracks), ('lyricData', lyrics), ('trackIds', ids), ('coverFiles', covers)]:
        encoded = json.dumps(value, ensure_ascii=False, separators=(',', ':'))
        template = template.replace('/* BUILD_' + key + ' */[]', encoded.replace('<', r'\u003c'))
    return template


def build(args, work):
    if hashlib.sha256(args.electron.read_bytes()).hexdigest() != ELECTRON_SHA256:
        raise ValueError('请使用 Electron 45.7.0 win32-x64 官方 ZIP')
    player = render(args.index)
    for name in ['go.mod', 'main_windows.go', 'unpack.go', 'unpack_test.go']:
        shutil.copyfile(SOURCE / name, work / name)
    if args.ico:
        subprocess.run(['rsrc', '-arch', 'amd64', '-ico', str(args.ico.resolve()),
                        '-o', 'icon_windows_amd64.syso'], cwd=work, check=True)
    with ZipFile(args.electron) as runtime, ZipFile(work / 'runtime.zip', 'w', ZIP_DEFLATED) as out:
        for entry in runtime.infolist():
            if entry.is_dir() or entry.filename == 'resources/default_app.asar':
                continue
            name = 'Lychee.exe' if entry.filename == 'electron.exe' else entry.filename
            with runtime.open(entry) as src, out.open(name, 'w') as dst:
                shutil.copyfileobj(src, dst)
        for name in ['main.js', 'package.json', 'setup.html']:
            out.write(SOURCE / name, 'resources/app/' + name)
        out.writestr('resources/app/player.html', player)
        if args.png:
            out.write(args.png, 'resources/app/icon.png')
    subprocess.run(['go', 'test', '.'], cwd=work, check=True)
    env = dict(os.environ, GOOS='windows', GOARCH='amd64', CGO_ENABLED='0')
    subprocess.run(['go', 'build', '-trimpath', '-ldflags=-s -w -H=windowsgui',
                    '-o', str(args.output.resolve()), '.'], cwd=work, env=env, check=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('index', type=Path)
    parser.add_argument('electron', type=Path)
    parser.add_argument('--ico', type=Path, default=SOURCE / 'icon.ico')
    parser.add_argument('--png', type=Path, default=SOURCE / 'icon.png')
    parser.add_argument('--output', type=Path, default=Path('Lychee.exe'))
    args = parser.parse_args()
    if args.output.exists():
        parser.error('输出已存在，请用 --output 指定新文件名')
    with tempfile.TemporaryDirectory() as folder:
        build(args, Path(folder))
