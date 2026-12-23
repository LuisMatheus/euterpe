import argparse
import json
import sys
from pathlib import Path
from studio import StudioError, import_ascii, export_project, analyse_chords, validate, compare, read_score

def main():
    parser=argparse.ArgumentParser(prog='euterpe-studio',description='Ferramentas locais para tablaturas MusicXML')
    sub=parser.add_subparsers(dest='cmd',required=True)
    imp=sub.add_parser('import',help='Importar tablatura em texto, PDF ou imagem para projeto JSON'); imp.add_argument('input'); imp.add_argument('-o','--output',required=True); imp.add_argument('--strings',type=int,choices=range(4,9),default=6)
    exp=sub.add_parser('export',help='Exportar projeto revisado para MusicXML'); exp.add_argument('input'); exp.add_argument('-o','--output',required=True)
    chords=sub.add_parser('chords',help='Analisar cifras em MusicXML'); chords.add_argument('input'); chords.add_argument('-o','--output'); chords.add_argument('--threshold',type=float,default=.90)
    val=sub.add_parser('validate',help='Validar MusicXML'); val.add_argument('input')
    diff=sub.add_parser('diff',help='Comparar MusicXML'); diff.add_argument('left'); diff.add_argument('right')
    args=parser.parse_args()
    try:
        if args.cmd in ('import','export','chords') and args.output and Path(args.input).resolve()==Path(args.output).resolve():
            raise StudioError('A saída precisa ter um caminho diferente do arquivo original.')
        if args.cmd in ('import','export','chords') and args.output and Path(args.output).exists():
            raise StudioError('O arquivo de saída já existe. Escolha outro caminho.')
        if args.cmd=='import':
            path=Path(args.input)
            if path.suffix.lower() in ('.pdf','.png','.jpg','.jpeg'):
                from visualocr import scan_document
                value=scan_document(path.read_bytes(),path.name,args.strings)
            else: value=import_ascii(path.read_text(encoding='utf8'),path.stem)
            Path(args.output).write_text(json.dumps(value,ensure_ascii=False,indent=2),encoding='utf8')
        elif args.cmd=='export': Path(args.output).write_text(export_project(json.loads(Path(args.input).read_text(encoding='utf8'))),encoding='utf8')
        elif args.cmd=='chords':
            if not .70<=args.threshold<=1: raise StudioError('O limite deve estar entre 0,70 e 1.')
            xml,report=analyse_chords(read_score(args.input),args.threshold, bool(args.output))
            if args.output: Path(args.output).write_text(xml,encoding='utf8')
            print(json.dumps(report,ensure_ascii=False,indent=2))
        elif args.cmd=='validate':
            issues=validate(read_score(args.input)); print(json.dumps(issues,ensure_ascii=False,indent=2)); return int(bool(issues))
        elif args.cmd=='diff': print(json.dumps(compare(read_score(args.left),read_score(args.right)),ensure_ascii=False,indent=2))
        return 0
    except (StudioError, OSError, ValueError) as exc:
        print('Erro: '+str(exc),file=sys.stderr); return 2
if __name__=='__main__': raise SystemExit(main())
