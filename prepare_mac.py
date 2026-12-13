"""Populate the Mac build directory from the original local library index."""
from pathlib import Path
import sys
import shutil
from build import render, SOURCE

if __name__ == '__main__':
    target = Path('Lychee')
    page = render(Path(sys.argv[1]))
    target.mkdir()
    for name in ['F.icns', 'Info.plist', 'Makefile', 'build.sh', 'main.m', 'check.sh']:
        shutil.copyfile(SOURCE / name, target / name)
    (target / 'player.html').write_text(page, encoding='utf-8')
