#!/usr/bin/env python3
"""Slice the existing v1.2 print-oriented meshes separately; never edit geometry."""
import json, os, struct, subprocess, tempfile, zipfile, hashlib
from pathlib import Path
import xml.etree.ElementTree as ET
ROOT=Path(__file__).resolve().parent.parent
OUT=ROOT/'output/3d-print'
VAL=ROOT/'output/validation'
SYS=Path(os.environ.get('BAMBU_SYS',Path.home()/'Library/Application Support/BambuStudio/system/BBL'))
BIN=os.environ.get('BAMBU_BIN','/Applications/BambuStudio.app/Contents/MacOS/BambuStudio')
m=json.loads((ROOT/'params/enclosure-params.json').read_text())['manufacturing']
def preset(rel):
    p=SYS/rel; d=json.loads(p.read_text())
    parent=p.parent/(d.get('inherits','')+'.json')
    if d.get('inherits') and parent.exists(): d={**preset(parent.relative_to(SYS)),**d}
    d.pop('inherits',None); return d
def center(src,dst):
    data=bytearray(src.read_bytes()); n=struct.unpack_from('<I',data,80)[0]
    xyz=[struct.unpack_from('<3f',data,84+50*i+12+12*j) for i in range(n) for j in range(3)]
    lo=[min(v[k] for v in xyz) for k in range(3)]; hi=[max(v[k] for v in xyz) for k in range(3)]
    shift=[128-(lo[0]+hi[0])/2,128-(lo[1]+hi[1])/2,-lo[2]]
    for i in range(n):
        for j in range(3):
            off=84+50*i+12+12*j; v=struct.unpack_from('<3f',data,off)
            struct.pack_into('<3f',data,off,*[v[k]+shift[k] for k in range(3)])
    dst.write_bytes(data); return [round(hi[k]-lo[k],3) for k in range(3)]
def write(p,d): p.write_text(json.dumps(d,ensure_ascii=False,indent=2))
def run(args,log):
    with log.open('w') as f: subprocess.run([BIN,*map(str,args)],cwd=log.parent,stdout=f,stderr=subprocess.STDOUT,check=True)
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
report=[]
with tempfile.TemporaryDirectory(prefix='k11c-split-') as tmp:
    t=Path(tmp)
    machine=preset('machine/Bambu Lab X1 Carbon 0.4 nozzle.json'); machine['curr_bed_type']=m['bedType']
    proc=preset('process/0.20mm Standard @BBL X1C.json')
    for k,v in {'layer_height':'layerHeightMm','wall_loops':'wallLoops','wall_generator':'wallGenerator','detect_thin_wall':'detectThinWall','top_shell_layers':'topShellLayers','bottom_shell_layers':'bottomShellLayers','sparse_infill_density':'sparseInfillDensity','sparse_infill_pattern':'sparseInfillPattern','enable_support':'enableSupport','brim_type':'brimType','curr_bed_type':'bedType'}.items(): proc[k]=str(m[v])
    write(t/'machine.json',machine);write(t/'process.json',proc)
    for part,color,slot,hexcolor in [('bottom_shell','black',4,'#161616'),('top_lid','white',2,'#FFFFFF')]:
        src=OUT/f'kickpi_k11c_{part}_v1.2.stl'
        stl=t/src.name; dims=center(src,stl)
        fil=preset('filament/'+m['filamentPreset']+'.json')
        fil['default_filament_colour']=[hexcolor];fil['filament_colour']=[hexcolor]
        write(t/'filament.json',fil); sd=t/part;sd.mkdir()
        fn=f'kickpi_k11c_{part}_v1.2_{color}_AMS{slot}.3mf'
        run(['--load-settings',str(t/'machine.json')+';'+str(t/'process.json'),'--load-filaments',t/'filament.json','--arrange','0','--orient','0','--slice','0','--outputdir',sd,'--export-3mf','sliced.3mf',stl],t/(part+'.log'))
        with zipfile.ZipFile(sd/'sliced.3mf') as zin,zipfile.ZipFile(OUT/fn,'w',compression=zipfile.ZIP_DEFLATED) as zout:
            for item in zin.infolist():
                if 'gcode' not in item.filename.lower():zout.writestr(item,zin.read(item.filename))
        with zipfile.ZipFile(OUT/fn) as z:
            project=json.loads(z.read('Metadata/project_settings.config')); model=ET.fromstring(z.read('Metadata/model_settings.config'))
            assert len(model.findall('object'))==1 and project['filament_colour']==[hexcolor] and project['enable_support']=='0'
            info=z.read('Metadata/slice_info.config').decode()
        reopen=t/(part+'_reopen');reopen.mkdir()
        run(['--slice','0','--outputdir',reopen,OUT/fn],t/(part+'_reopen.log'))
        report.append({'file':fn,'source_sha256':sha(src),'project_sha256':sha(OUT/fn),'dimensions_mm':dims,'ams_slot_at_send':slot,'preview_color':hexcolor,'slice_info':info,'reopen_passed':True})
        print(fn,dims,info,flush=True)
write(VAL/'separate-plates-v1.2.json',report)
