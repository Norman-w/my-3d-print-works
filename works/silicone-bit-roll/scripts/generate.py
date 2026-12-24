#!/usr/bin/env python3
"""Generate actual OpenSCAD mold, validate mesh and pack Bambu X1C project; never prints."""
import argparse, collections, json, math, os, pathlib, shutil, struct, subprocess, sys, tempfile, zipfile
ROOT=pathlib.Path(__file__).resolve().parents[1]
PROFILES=pathlib.Path(os.environ.get('BAMBU_PROFILES','/Applications/BambuStudio.app/Contents/Resources/profiles/BBL'))
BAMBU=os.environ.get('BAMBU_STUDIO','/Applications/BambuStudio.app/Contents/MacOS/BambuStudio')
PRESETS={'coarse':[[6.35,50,19,15]], 'fine':[[4,45,19,20]], 'fine_plus_adapters':[[4,45,19,20],[6.35,45,19,2]]}
def validate_specs(specs):
    if not isinstance(specs,list) or not 1<=len(specs)<=10: raise ValueError("输入1–10组批头规格")
    result=[]
    for row in specs:
        if not isinstance(row,list) or len(row)!=4 or any(isinstance(n,bool) or not isinstance(n,(int,float)) or not math.isfinite(n) for n in row): raise ValueError("尺寸须为有限数字")
        af,length,grip,n=row
        if not 3<=af<=12 or not 20<=length<=100 or not 8<=grip<=length-8 or n!=int(n) or not 1<=n<=80:raise ValueError("规格范围：对边3–12、长度20–100、夹持8至长度减8、数量1–80")
        result.append([af,length,grip,int(n)])
    if not 2<=sum(x[3] for x in result)<=80:raise ValueError("全部数量2–80")
    return result

def dimensions(specs):
    bits=[(af,l,g) for af,l,g,n in specs for _ in range(n)]
    corners=[af/math.cos(math.pi/6) for af,l,g in bits]
    widths=[d-0.1+4 for d in corners]
    pitches=[math.ceil((d+max(2,min(3,b[0]/2)))*2)/2 for d,b in zip(corners,bits)]
    edge=2.5 if len(bits)%2 else 1
    body_x=widths[0]/2+edge+sum((a+b)/2 for a,b in zip(pitches,pitches[1:]))+widths[-1]/2+edge
    body_y=2*max(b[1] for b in bits)-18
    if body_y<2*max(b[2] for b in bits)+max(corners):raise ValueError("两排夹持区过近；请缩短夹持长度")
    center_z=[4.4+d/2 for d in corners]
    seam=3.0
    radius=(body_x+seam)/(2*math.pi)
    stud_x=max(5.5,widths[0]/2+edge)
    strap_radius=radius+2.65
    root_radius=radius-0.2
    radii=[root_radius+(strap_radius-root_radius)*i/16 for i in range(17)]
    ramp=sum(math.sqrt(a*a+b*b-2*a*b*math.cos(seam/radius/16)) for a,b in zip(radii,radii[1:]))
    target_distance=ramp+strap_radius*stud_x/radius
    first=target_distance/1.03
    strap=first+30+7
    if radius<=max(center_z)+max(corners)/2:raise ValueError('数量太少，闭合半径不足以容纳实际批头；不能一圈闭合。')
    if first<5.0:raise ValueError('第一扣孔离绑带根部过近，不能安全生成。')
    outer=[body_x+strap+6,body_y+6]
    # Allow 4mm edge margin (nominal 256x256). Arrangement and slicing still checked.
    if max(outer)>250:raise ValueError(f"该完整模具{outer[0]:.1f}×{outer[1]:.1f}mm超过X1C单盘250mm有效设计边界，无法不拆模一体浇注。请减少数量、分成独立硅胶卷，或另行设计经验证的密封拼接模具；不缩间距。")
    return {'body_x_mm':body_x,'body_y_mm':body_y,'strap_mm':strap,'outer_x_mm':outer[0],'outer_y_mm':outer[1],'roll_radius_mm':radius,'seam_gap_mm':seam,'edge_margin_mm':edge,'strap_radius_mm':strap_radius,'outer_shell_d_mm':2*radius+2.4,'outer_caliper_radial_estimate_mm':2*radius+2.4+5,'first_hole_mm':first,'buckle_target_path_mm':target_distance,'strap_root_ramp_mm':ramp,'buckle_target_stretch_pct':3.0,'buckle_hole_center_alignment_mm':0.0}

def run(args,timeout=180):
    p=subprocess.run([str(a) for a in args],capture_output=True,text=True,timeout=timeout,cwd=ROOT)
    if p.returncode:raise RuntimeError(f"{pathlib.Path(str(args[0])).name}: {(p.stderr+p.stdout)[-3500:]}")
    return p.stdout+p.stderr

def render(specs,target,dest):
    run(['openscad','--hardwarnings','--export-format','binstl','-D','specs='+json.dumps(specs,separators=(',',':')),'-D',f'target="{target}"','-o',dest,ROOT/'src/model.scad'])
def inspect(path):
    data=path.read_bytes(); n=struct.unpack_from('<I',data,80)[0]
    if len(data)!=84+50*n or n==0:raise ValueError('Invalid binary STL')
    edges=collections.Counter(); ids={}; parents=[]; coords=[]; vol=0
    def getid(v):
        k=tuple(round(i,6) for i in v)
        if k not in ids:ids[k]=len(parents);parents.append(len(parents));coords.append(v)
        return ids[k]
    def root(i):
        while parents[i]!=i:parents[i]=parents[parents[i]];i=parents[i]
        return i
    for j in range(n):
        a,b,c=[struct.unpack_from('<fff',data,84+j*50+12+12*k) for k in range(3)]
        ij=[getid(v) for v in (a,b,c)]
        if len(set(ij))!=3:raise ValueError('Degenerate face')
        for i,k in zip(ij,ij[1:]+ij[:1]):
            edges[tuple(sorted((i,k)))]+=1
            parents[root(i)]=root(k)
        cross=(b[1]*c[2]-b[2]*c[1],b[2]*c[0]-b[0]*c[2],b[0]*c[1]-b[1]*c[0])
        vol+=sum(x*y for x,y in zip(a,cross))/6
    comp=len({root(i) for i in range(len(parents))})
    if any(v!=2 for v in edges.values()) or vol<=0 or comp!=1:raise ValueError(f"Mesh not single watertight positive solid: {path.name} / {comp} components")
    dims=[max(v[i] for v in coords)-min(v[i] for v in coords) for i in range(3)]
    return {'triangles':n,'connected_components':comp,'watertight':True,'volume_mm3':vol,'size_mm':dims}

def rolled_caliper(path):
    """Max cross-sectional caliper distance on the real assembled mesh's
    XZ projection. Convex hull excludes longitudinal length and avoids bbox
    orientation dependency. The result is nominal rigid geometry, not FEA."""
    data=path.read_bytes(); n=struct.unpack_from('<I',data,80)[0]
    pts=sorted({(round(v[0],5),round(v[2],5)) for j in range(n) for k in range(3)
                for v in [struct.unpack_from('<fff',data,84+j*50+12+12*k)]})
    def cross(o,a,b):return (a[0]-o[0])*(b[1]-o[1])-(a[1]-o[1])*(b[0]-o[0])
    def chain(seq):
        out=[]
        for p in seq:
            while len(out)>1 and cross(out[-2],out[-1],p)<=0:out.pop()
            out.append(p)
        return out
    hull=chain(pts)[:-1]+chain(reversed(pts))[:-1]
    return max(math.hypot(a[0]-b[0],a[1]-b[1]) for a in hull for b in hull)

def resolved(kind,name):
    d=json.loads((PROFILES/kind/(name+'.json')).read_text());p=d.get('inherits')
    if p:d={**resolved(kind,p),**d}
    d.pop('inherits',None)
    return d

def profiles(dest):
    m=resolved('machine','Bambu Lab X1 Carbon 0.4 nozzle');m['curr_bed_type']='Textured PEI Plate'
    p=resolved('process','0.20mm Standard @BBL X1C');p.update(wall_loops='5',top_shell_layers='5',bottom_shell_layers='5',sparse_infill_density='20%',enable_support='0',brim_type='no_brim')
    f=resolved('filament','Generic PETG')
    out=[]
    for name,d in [('machine',m),('process',p),('filament',f)]:
        target=dest/(name+'.json');target.write_text(json.dumps(d));out.append(target)
    return out

def generate(specs,out,slice_check=False,previews=False):
    specs=validate_specs(specs);sizes=dimensions(specs)
    out=pathlib.Path(out);out.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='silicone-bit-mold-') as d:
        temp=pathlib.Path(d)
        stls=[]; meshes={}
        for target in ['tray','lid','insert_left','insert_right','cast']:
            path=temp/(target+'.stl');render(specs,target,path);meshes[target]=inspect(path)
            if target!='cast':stls.append(path)
            if target!='cast' and max(meshes[target]['size_mm'][:2])>250:raise ValueError("实际网格超过单盘设计边界")
        collision={}
        for target in ['mold_collision','insert_collision','rolled_collision','buckle_collision','strap_piece_collision','strap_shell_collision']:
            dest=temp/(target+'.stl')
            p=subprocess.run(['openscad','--hardwarnings','--export-format','binstl','-D','specs='+json.dumps(specs,separators=(',',':')),'-D',f'target="{target}"','-o',str(dest),str(ROOT/'src/model.scad')],capture_output=True,text=True,timeout=120)
            if 'Current top level object is empty' not in p.stderr+p.stdout:raise ValueError('闭合干涉检查未确认空集: '+target)
            collision[target]='empty'
        rolled_mesh=temp/'rolled_assembly.stl';render(specs,'rolled',rolled_mesh);sizes['measured_rolled_caliper_mm']=rolled_caliper(rolled_mesh)
        m,p,f=profiles(temp)
        project=temp/'bit_roll_mold.3mf'
        run([BAMBU,'--datadir',temp/'bambu','--load-settings',f'{m};{p}','--load-filaments',f,'--arrange','1','--orient','0','--export-3mf',project.name,'--outputdir',temp,*stls])
        with zipfile.ZipFile(project) as z:
            cfg=json.loads(z.read('Metadata/project_settings.config'))
            if cfg.get('filament_type')!=['PETG'] or cfg.get('printable_area')!=['0x0','256x0','256x256','0x256']:raise ValueError('X1C PETG profile validation failed')
            import xml.etree.ElementTree as ET
            tree=ET.fromstring(z.read('Metadata/model_settings.config'))
            plates=tree.findall('plate')
            instances=sum(len(p.findall('model_instance')) for p in plates)
            if len(plates)!=1 or instances!=4:raise ValueError(f"自动排版不是完整单盘四对象：{len(plates)}盘/{instances}件")
            (out/'plate.png').write_bytes(z.read('Metadata/plate_1.png'))
        result={'specs':specs,'dimensions':sizes,'meshes':meshes,'collision':collision,'buckle_fit':{'neck_d_mm':4.7,'hole_d_mm':5.0,'head_d_mm':7.2,'neck_h_mm':3.0,'strap_t_mm':2.8,'expected_radial_clearance_mm':0.15,'fit_scope':'geometric target, physical elastic preload and tear strength unverified'},'slice_check':'not requested','plate_count':1,'objects':4,'profile':'X1C 0.4 / Generic PETG / 0.20 mm / 5 walls / 20% infill / support off'}
        if slice_check:
            s=temp/'slice';s.mkdir()
            run([BAMBU,'--datadir',temp/'bambu','--slice','0','--outputdir',s,project],timeout=600)
            result['slice_check']=json.loads((s/'result.json').read_text())
        shutil.copyfile(project,out/'bit_roll_mold.3mf')
        for path in stls:shutil.copyfile(path,out/path.name)
        shutil.copyfile(temp/'cast.stl',out/'cast_reference.stl')
        if previews:
            for target in ['layout','assembly','rolled']:
                camera='0,0,0,125,0,315,200' if target=='rolled' else '0,0,0,54.7356,0,45,200'
                run(['openscad','-D','specs='+json.dumps(specs,separators=(',',':')),'-D',f'target="{target}"','--imgsize=1400,1000','--camera='+camera,'--viewall','--autocenter','--projection=o','--view=axes','-o',out/(target+'.png'),ROOT/'src/model.scad'])
        (out/'validation.json').write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n')
        return result

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    group=parser.add_mutually_exclusive_group(required=True)
    group.add_argument('--preset',choices=PRESETS)
    group.add_argument('--specs',type=json.loads)
    parser.add_argument('--output',required=True)
    parser.add_argument('--slice-check',action='store_true')
    parser.add_argument('--previews',action='store_true')
    args=parser.parse_args()
    print(json.dumps(generate(args.specs or PRESETS[args.preset],args.output,args.slice_check,args.previews),ensure_ascii=False,indent=2))
