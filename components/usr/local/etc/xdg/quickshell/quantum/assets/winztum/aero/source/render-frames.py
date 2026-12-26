from pathlib import Path
from PIL import Image
import subprocess,io,sys
src=Path(__file__).parent;out=Path(sys.argv[1])
parts=['topleft','top','topright','left','center','right','bottomleft','bottom','bottomright']
def frame(svg,prefix,target,w=96,h=64,b=8):
 canvas=Image.new('RGBA',(w,h));xs=[0,b,w-b,w];ys=[0,b,h-b,h]
 for i,part in enumerate(parts):
  element=(prefix+'-' if prefix else '')+part
  p=subprocess.run(['rsvg-convert','-i',element,str(src/svg)],stdout=subprocess.PIPE,stderr=subprocess.PIPE)
  if p.returncode:
   if b'no dimensions' in p.stderr: continue
   raise ValueError((svg,element,p.stderr.decode()))
  im=Image.open(io.BytesIO(p.stdout)).convert('RGBA')
  x=i%3;y=i//3;box=(xs[x],ys[y],xs[x+1],ys[y+1]);im=im.resize((box[2]-box[0],box[3]-box[1]),Image.Resampling.LANCZOS);canvas.paste(im,box[:2])
 canvas.save(out/target)
frame('panel.svg','vistasouth','panel.png',96,48)
for state,prefix in [('normal','normal'),('hover','normal-hover'),('focus','focus'),('minimized','minimized')]: frame('tasks.svg',prefix,'task-'+state+'.png',96,48)
frame('dialog.svg','','dialog.png',96,96)
for state in ('normal','hover','pressed'): frame('start-buttons.svg',state,'menu-'+state+'.png',96,48)
frame('viewitem.svg','hover','item-hover.png',96,48)
