"""Build the public manuscript with existing, externally supplied dependencies.

No downloads, package installation, model estimation or release-PDF overwrite.
"""
from pathlib import Path
import argparse,hashlib,importlib.util,json,os,re,shutil,subprocess

ROOT=Path(__file__).resolve().parent
def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--template-dir',type=Path,help='Directory containing the complete official sn-jnl template distribution.')
    parser.add_argument('--check-only',action='store_true',help='Check source and installed dependencies without compiling or staging fonts.')
    args=parser.parse_args()
    engine=shutil.which('xelatex')
    if not engine:raise SystemExit('XeLaTeX is required. Install/configure it separately.')
    env=os.environ.copy()
    if args.template_dir:
        folder=args.template_dir.resolve()
        candidates=list(folder.rglob('sn-jnl.cls'))
        if not candidates:raise SystemExit('The supplied complete template directory has no sn-jnl.cls.')
        env['TEXINPUTS']=str(candidates[0].parent)+'//'+os.pathsep+env.get('TEXINPUTS','')
    finder=shutil.which('kpsewhich')
    if not finder:raise SystemExit('kpsewhich is required to check external LaTeX dependencies.')
    required=['sn-jnl.cls','amsthm.sty','appendix.sty','cuted.sty','threeparttable.sty','fontspec.sty','booktabs.sty','xurl.sty','placeins.sty','enumitem.sty']
    missing=[name for name in required if not subprocess.run([finder,name],env=env,cwd=ROOT,capture_output=True).stdout.strip()]
    if missing:raise SystemExit('Missing external dependencies: '+', '.join(missing)+'. See THIRD_PARTY_NOTICES.md; nothing was installed.')
    source=ROOT/'main.tex';before=hashlib.sha256(source.read_bytes()).hexdigest()
    if args.check_only:
        print(json.dumps({'status':'PASS','external_TeX_dependencies_found':required,'source_sha256':before,'fonts':'See font-profile.json; fonts are staged only during an actual build.'}));return
    from pypdf import PdfReader
    spec=importlib.util.spec_from_file_location('font_helper',ROOT/'compile_published.py');helper=importlib.util.module_from_spec(spec);spec.loader.exec_module(helper)
    fonts=helper.stage_fonts(ROOT)
    output=ROOT/'build';output.mkdir(exist_ok=True)
    engine_name=subprocess.run([engine,'--version'],capture_output=True,text=True).stdout
    flags=['-disable-installer'] if 'MiKTeX' in engine_name else []
    for number in range(1,4):
        p=subprocess.run([engine,*flags,'-no-shell-escape','-interaction=nonstopmode','-halt-on-error','-file-line-error','-output-directory='+str(output),'-jobname=Network_of_Peace','main.tex'],cwd=ROOT,env=env,capture_output=True)
        (output/f'compile-{number}.txt').write_bytes(p.stdout+p.stderr)
        if p.returncode:raise RuntimeError((p.stdout+p.stderr).decode(errors='replace')[-5000:])
    log=(output/'Network_of_Peace.log').read_text(errors='replace')
    errors=[line for line in log.splitlines() if re.search(r'undefined|Missing character|multiply defined|^!',line,re.I)]
    if errors:raise RuntimeError('\n'.join(errors))
    assert hashlib.sha256(source.read_bytes()).hexdigest()==before
    pdf=output/'Network_of_Peace.pdf';pages=len(PdfReader(pdf).pages)
    assert pages<20,f'Expected fewer than 20 pages, got {pages}.'
    result={'status':'PASS','pages':pages,'source_sha256':before,'pdf_sha256':hashlib.sha256(pdf.read_bytes()).hexdigest(),'font_profile':fonts['profile'],'output':'build/Network_of_Peace.pdf'}
    (output/'verification.json').write_text(json.dumps(result,indent=2))
    print(json.dumps(result))
if __name__=='__main__':main()
