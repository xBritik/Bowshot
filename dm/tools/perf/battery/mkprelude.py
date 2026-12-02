import os
import sys
a,b,c,st=sys.argv[1:5]
src=open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../../games/0400486024DEC000/perf.tsv')).read()
old='f2000:A~f12,f2300:A~f12,f2600:A~f12\t3400'
assert old in src
new=f'f{a}:A~f12,f{b}:A~f12,f{c}:A~f12\t{st}'
p=os.path.expanduser('~/Library/Application Support/nxnative/0400486024DEC000/perf/perf.tsv')
open(p,'w').write(src.replace(old,new)); print('perf.tsv override:',new)
