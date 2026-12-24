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

def validate_mode(mode):
    if mode not in ('compact','standard'):raise ValueError('铰链仅支持紧凑15A或标准模式，不允许任意极小半径')
    return mode
def dimensions(specs,thickness=None,mode='compact'):
    """Read authoritative SCAD manifest. No duplicated dimensional formula."""
    specs=validate_specs(specs);mode=validate_mode(mode)
    with tempfile.TemporaryDirectory(prefix='silicone-bit-manifest-') as d:
        dest=pathlib.Path(d)/'manifest.echo'
        args=['openscad','--hardwarnings','-D','specs='+json.dumps(specs,separators=(',',':')),
              '-D',f'hinge_mode="{mode}"','-D','target="manifest"']
        if thickness is not None:args+=['-D',f'closed_t={thickness}']
        run([*args,'-o',dest,ROOT/'src/model.scad'])
        records=[json.loads(v.removeprefix('ECHO: ')) for v in dest.read_text().splitlines() if v.startswith('ECHO: [')]
    manifest=next(v for v in records if v[0]=='BIT_FOLD_MANIFEST')
    result=dict(manifest[1:]);result['snap_fit']=dict(result['snap_fit'])
    keys=['af','l','g','d','w','pos','near','escape']
    result['slots']=[[dict(zip(keys,v)) for v in row] for row in result['slots']]
    result['oversize_back_clearance_mm']=None if result['oversize_back_clearance_mm']<0 else result['oversize_back_clearance_mm']
    x,y=result['outer_x_mm'],result['outer_y_mm']
    if max(x,y)>250:raise ValueError(f"完整模具{x:.1f}×{y:.1f}mm超过单盘250mm有效边界；不缩小槽壁或改为错误拼模。请减少分组容量。")
    return result

def run(args,timeout=180):
    p=subprocess.run([str(a) for a in args],capture_output=True,text=True,timeout=timeout,cwd=ROOT)
    if p.returncode:raise RuntimeError(f"{pathlib.Path(str(args[0])).name}: {(p.stderr+p.stdout)[-3500:]}")
    return p.stdout+p.stderr

def scad_args(specs,target,dest,thickness,angle=None,mode="compact"):
    args=['openscad','--hardwarnings','--export-format','binstl','-D','specs='+json.dumps(specs,separators=(',',':')),'-D',f'closed_t={thickness}','-D',f'hinge_mode="{mode}"','-D',f'target="{target}"']
    if angle is not None:args+=['-D',f'pin_pull={angle}' if target=='pin_mold_collision' else f'fold_angle={angle}']
    return [*args,'-o',dest,ROOT/'src/model.scad']
def render(specs,target,dest,thickness,mode="compact"):
    run(scad_args(specs,target,dest,thickness,mode=mode))
def empty_check(specs,target,temp,thickness,angle=None,mode="compact"):
    path=temp/f'check-{target}-{angle}.stl'
    p=subprocess.run([str(v) for v in scad_args(specs,target,path,thickness,angle,mode)],capture_output=True,text=True,timeout=120)
    if 'Current top level object is empty' in p.stderr+p.stdout:return True
    if p.returncode==0 and path.exists():return False
    raise RuntimeError('OpenSCAD interference check failed: '+(p.stderr+p.stdout)[-1000:])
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

def mesh_bounds(path):
    data=path.read_bytes();n=struct.unpack_from('<I',data,80)[0]
    vs=[struct.unpack_from('<fff',data,84+j*50+12+12*k) for j in range(n) for k in range(3)]
    return [max(v[i] for v in vs)-min(v[i] for v in vs) for i in range(3)]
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

def generate(specs,out,slice_check=False,previews=False,mode="compact"):
    specs=validate_specs(specs);mode=validate_mode(mode)
    sizes=dimensions(specs,mode=mode);T=sizes['closed_thickness_mm']
    out=pathlib.Path(out);out.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='silicone-bit-fold-') as d:
        temp=pathlib.Path(d)
        # Choose the proposed thickness; increase only if actual upper/lower
        # rigid geometry does not close. Preserve all groove/edge dimensions.
        for attempt in range(8):
            if empty_check(specs,'collision',temp,T,mode=mode):break
            T+=.5
        else:raise ValueError('无法在合理厚度闭合，请调整规格组')
        sizes=dimensions(specs,T,mode)
        if not empty_check(specs,'escape_projection_collision',temp,T,mode=mode):
            raise ValueError('较大批头对面未形成完整逃位；需增加局部专用槽，不生成错误模具')
        stls=[];meshes={}
        for target in ['tray','lid','pin_comb','cast']:
            path=temp/(target+'.stl');render(specs,target,path,T,mode);meshes[target]=inspect(path)
            if target!='cast':stls.append(path)
            if target!='cast' and max(meshes[target]['size_mm'][:2])>250:raise ValueError('实际模具超过单盘设计边界')
        if not empty_check(specs,'mold_collision',temp,T,mode=mode):raise ValueError('闭模干涉，生成取消')
        if not empty_check(specs,'pin_cast_collision',temp,T,mode=mode):raise ValueError('扣孔抽芯与成品孔壁干涉')
        pull_steps=[0,2,4,8,12]
        pin_contacts=[q for q in pull_steps if not empty_check(specs,'pin_mold_collision',temp,T,q,mode)]
        if pin_contacts:raise ValueError(f'抽芯梳与模具干涉：{pin_contacts}')
        angles=[0,30,60,90,120,135,150,155,160,165,170,175,178,179,180]
        hard_contacts=[a for a in angles if not empty_check(specs,'motion_inner',temp,T,a,mode)]
        if hard_contacts:raise ValueError(f'折叠时批头或内侧夹槽硬干涉：{hard_contacts}°')
        soft_contacts=[a for a in angles if not empty_check(specs,'motion_all',temp,T,a,mode)]
        if 180 in soft_contacts:raise ValueError('软扣闭合姿态有几何重叠')
        rim_contacts=[a for a in angles if not empty_check(specs,'motion_rim_only',temp,T,a,mode)]
        if rim_contacts:raise ValueError(f'平滑边墙折叠干涉：{rim_contacts}°')
        hinge_contacts=[a for a in angles if not empty_check(specs,'hinge_clearance',temp,T,a,mode)]
        if hinge_contacts:raise ValueError(f'短铰链与批头/槽位干涉：{hinge_contacts}°')
        closed=temp/'closed.stl';render(specs,'closed',closed,T,mode);sizes['measured_closed_envelope_mm']=mesh_bounds(closed)
        m,p,f=profiles(temp)
        project=temp/'bit_fold_mold.3mf'
        run([BAMBU,'--datadir',temp/'bambu','--load-settings',f'{m};{p}','--load-filaments',f,'--arrange','1','--orient','0','--export-3mf',project.name,'--outputdir',temp,*stls])
        with zipfile.ZipFile(project) as z:
            cfg=json.loads(z.read('Metadata/project_settings.config'))
            if cfg.get('filament_type')!=['PETG'] or cfg.get('printable_area')!=['0x0','256x0','256x256','0x256']:raise ValueError('X1C PETG profile validation failed')
            import xml.etree.ElementTree as ET
            tree=ET.fromstring(z.read('Metadata/model_settings.config'))
            plates=tree.findall('plate');instances=sum(len(p.findall('model_instance')) for p in plates)
            if len(plates)!=1 or instances!=3:raise ValueError(f"自动排版不是完整单盘两模加抽芯：{len(plates)}盘/{instances}件")
            (out/'plate.png').write_bytes(z.read('Metadata/plate_1.png'))
        result={'specs':specs,'dimensions':sizes,'meshes':meshes,
                'collision':{'closed_all':'empty','mold_collision':'empty','oversize_projection':'empty','hard_motion_angles':angles,'hard_motion_contact_angles':hard_contacts,'soft_latch_snap_contact_angles':soft_contacts,'smooth_rim_contact_angles':rim_contacts,'hinge_bit_contact_angles':hinge_contacts,'soft_latch_closed':'empty','pin_cast_collision':'empty','pin_withdrawal_steps_mm':pull_steps,'pin_mold_contact_steps_mm':pin_contacts},
                'snap_fit':sizes['snap_fit'],'slice_check':'not requested','plate_count':1,'objects':3,
                'profile':'X1C 0.4 / Generic PETG / 0.20 mm / 5 walls / 20% infill / support off',
                'unverified':['silicone hinge cyclic bending and demolding','mushroom snap press-in retention/force and core release','real bit dimensions and extraction','leakage of mold seams']}
        if slice_check:
            s=temp/'slice';s.mkdir()
            run([BAMBU,'--datadir',temp/'bambu','--slice','0','--outputdir',s,project],timeout=600)
            result['slice_check']=json.loads((s/'result.json').read_text())
        shutil.copyfile(project,out/'bit_roll_mold.3mf')
        for path in stls:shutil.copyfile(path,out/path.name)
        shutil.copyfile(temp/'cast.stl',out/'cast_reference.stl')
        if previews:
            for target in ['layout','assembly','closed','closed_inspection','snap_section','hinge_section','hinge_closed_section']:
                camera='0,0,0,90,0,90,200' if target.endswith('section') else ('0,0,0,65,0,35,200' if target.startswith('closed') else '0,0,0,54.7356,0,45,200')
                dest=out/('rolled.png' if target=='closed' else target+'.png')
                run(['openscad','-D','specs='+json.dumps(specs,separators=(',',':')),'-D',f'closed_t={T}','-D',f'hinge_mode="{mode}"','-D',f'target="{target}"','--imgsize=1400,1000','--camera='+camera,'--viewall','--autocenter','--projection=o','--view=axes','-o',dest,ROOT/'src/model.scad'])
        (out/'validation.json').write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n')
        return result

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    group=parser.add_mutually_exclusive_group(required=True)
    group.add_argument('--preset',choices=PRESETS)
    group.add_argument('--specs',type=json.loads)
    parser.add_argument('--output',required=True)
    parser.add_argument('--hinge-mode',choices=['compact','standard'],default='compact')
    parser.add_argument('--slice-check',action='store_true')
    parser.add_argument('--previews',action='store_true')
    args=parser.parse_args()
    print(json.dumps(generate(args.specs or PRESETS[args.preset],args.output,args.slice_check,args.previews,args.hinge_mode),ensure_ascii=False,indent=2))
