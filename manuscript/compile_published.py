"""Compile a published-appearance draft using existing licensed local fonts.

Run beside main.tex and jcss-published.sty: python compile_published.py
Alternatively supply the listed fonts in ./fonts/ and run XeLaTeX three times.
No downloads, installation, upload, or font redistribution is performed.
"""
from pathlib import Path
import json
import os
import shutil
import subprocess

TIMES_FILES = ['times.ttf', 'timesbd.ttf', 'timesi.ttf', 'timesbi.ttf']
PROFILES = {
    'myriad': ['MyriadPro-Regular.otf', 'MyriadPro-It.otf', 'MyriadPro-Bold.otf',
               'MyriadPro-BoldIt.otf', 'MyriadPro-Semibold.otf'],
    'segoe': ['segoeui.ttf', 'segoeuii.ttf', 'segoeuib.ttf', 'segoeuiz.ttf', 'seguisb.ttf'],
}


def stage_fonts(directory):
    directory = Path(directory)
    target = directory / 'fonts'
    target.mkdir(exist_ok=True)
    windows = Path(os.environ.get('WINDIR', 'C:/Windows'))
    programs = Path(os.environ.get('ProgramFiles', 'C:/Program Files'))
    roots = [windows / 'Fonts', programs / 'Adobe/Acrobat DC/Resource/Font',
             programs / 'Adobe/Acrobat DC/Acrobat/WebResources/Resource0/OWP/default/fonts']
    extra = os.environ.get('JCSS_FONT_DIR')
    if extra:
        roots.insert(0, Path(extra))
    requested = os.environ.get('JCSS_FONT_PROFILE')
    saved = directory / 'font-profile.json'
    if requested:
        profile = requested.lower()
    elif saved.exists():
        profile = json.loads(saved.read_text(encoding='utf-8'))['profile']
    else:
        profile = 'myriad' if all(any((r / name).is_file() for r in roots) for name in PROFILES['myriad']) else 'segoe'
    if profile not in PROFILES:
        raise RuntimeError('JCSS_FONT_PROFILE must be myriad or segoe.')
    names = TIMES_FILES + PROFILES[profile]
    provenance = {}
    for name in names:
        local = target / name
        if local.exists():
            provenance[name] = 'Supplied fonts/' + name
            continue
        candidate = next((r / name for r in roots if (r / name).is_file()), None)
        if candidate is None:
            raise RuntimeError('Required local font not found: ' + name + '. Supply it in fonts/ or set JCSS_FONT_DIR. Do not silently substitute a different typeface.')
        shutil.copy2(candidate, local)
        provenance[name] = str(candidate)
    regular, italic, bold, bolditalic, semibold = PROFILES[profile]
    font_tex = (
        '% Explicit font profile: ' + profile + '. Font files are external licensed dependencies.\n' +
        r'\setmainfont{times.ttf}[Path=fonts/,BoldFont=timesbd.ttf,ItalicFont=timesi.ttf,BoldItalicFont=timesbi.ttf,Ligatures=TeX]' + '\n' +
        rf'\setsansfont{{{regular}}}[Path=fonts/,BoldFont={bold},ItalicFont={italic},BoldItalicFont={bolditalic},Ligatures=TeX]' + '\n' +
        rf'\newfontfamily\JCSSSemibold{{{semibold}}}[Path=fonts/,BoldFont={semibold},ItalicFont={italic},Ligatures=TeX]' + '\n' +
        rf'\newfontfamily\JCSSTitleFont{{{semibold}}}[Path=fonts/,FakeStretch=0.90,Ligatures=TeX]' + '\n' +
        rf'\newfontfamily\JCSSRunningFont{{{regular}}}[Path=fonts/,FakeStretch=0.90,Ligatures=TeX]' + '\n')
    (directory / 'font-profile.tex').write_text(font_tex, encoding='utf-8')
    details = {'profile': profile, 'family': 'Myriad Pro' if profile == 'myriad' else 'Segoe UI',
               'files': names, 'approximation': 'Title/header faces narrowed to 90%; Segoe UI substitutes for unavailable Myriad Pro' if profile == 'segoe' else 'Available Myriad faces narrowed to 90% to approximate SemiCondensed faces'}
    saved.write_text(json.dumps(details, indent=2) + '\n', encoding='utf-8')
    return {**details, 'provenance': provenance}


def main():
    directory = Path(__file__).resolve().parent
    stage_fonts(directory)
    engine = shutil.which('xelatex')
    if not engine:
        raise RuntimeError('XeLaTeX is required; dependency installation is not automatic.')
    for i in range(1, 4):
        run = subprocess.run([engine, '-disable-installer', '-no-shell-escape', '-interaction=nonstopmode', '-halt-on-error', 'main.tex'], cwd=directory, capture_output=True)
        (directory / f'compile-{i}.txt').write_bytes(run.stdout + run.stderr)
        if run.returncode:
            raise RuntimeError(run.stdout.decode(errors='replace')[-3500:])
    print('Compiled main.pdf with XeLaTeX and locally supplied fonts.')


if __name__ == '__main__':
    main()
