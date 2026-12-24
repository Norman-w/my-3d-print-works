#!/usr/bin/env python3
"""Local-only tool; run on Mac mini with OpenSCAD and Bambu Studio installed."""
import argparse, json, pathlib, secrets, sys, tempfile, time, shutil, threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse,parse_qs
from http.cookies import SimpleCookie
ROOT=pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'scripts'))
from generate import generate, validate_specs, dimensions, validate_mode
JOBS=pathlib.Path(tempfile.gettempdir())/'bit-roll-web-jobs'
JOBS.mkdir(mode=0o700,exist_ok=True)
TOKEN=secrets.token_urlsafe(16)
LOCK=threading.Lock()
ACCESS=None
ALLOWED={'bit_roll_mold.3mf':'application/vnd.ms-package.3dmanufacturing-3dmodel+xml','layout.png':'image/png','assembly.png':'image/png','rolled.png':'image/png','closed_inspection.png':'image/png','snap_section.png':'image/png','hinge_section.png':'image/png','hinge_closed_section.png':'image/png','plate.png':'image/png','validation.json':'application/json'}
class Handler(BaseHTTPRequestHandler):
    def send(self,status,data,typ,extra={}):
        self.send_response(status);self.send_header('Content-Type',typ);self.send_header('Content-Length',str(len(data)));self.send_header('Cache-Control','no-store')
        for k,v in extra.items():self.send_header(k,v)
        self.end_headers();self.wfile.write(data)
    def reply(self,status,obj):
        self.send(status,json.dumps(obj,ensure_ascii=False).encode(),'application/json; charset=utf-8')
    def authorized(self):
        if ACCESS is None:return True
        c=SimpleCookie(self.headers.get('Cookie',''))
        return 'bitroll_access' in c and secrets.compare_digest(c['bitroll_access'].value,ACCESS)
    def log_message(self,fmt,*args):
        # Avoid recording bearer access links.
        print(self.address_string(),self.command,urlparse(self.path).path,flush=True)
    def do_GET(self):
        parsed=urlparse(self.path);path=parsed.path
        if ACCESS is not None and path=='/access':
            token=parse_qs(parsed.query).get('token',[''])[0]
            if not secrets.compare_digest(token,ACCESS):self.reply(403,{'error':'访问码错误'});return
            self.send(303,b'','text/plain',{'Location':'/','Set-Cookie':'bitroll_access='+ACCESS+'; Path=/; HttpOnly; SameSite=Strict'})
            return
        if not self.authorized():self.reply(403,{'error':'请使用私人访问链接'});return
        if path=='/':
            html=(ROOT/'web/index.html').read_text().replace('__CSRF_TOKEN__',TOKEN)
            self.send(200,html.encode(),'text/html; charset=utf-8');return
        parts=path.strip('/').split('/')
        if len(parts)==3 and parts[0]=='job' and len(parts[1])==32 and all(c in '0123456789abcdef' for c in parts[1]) and parts[2] in ALLOWED:
            file=JOBS/parts[1]/parts[2]
            if file.is_file():
                extra={'Content-Disposition':'attachment; filename="bit_roll_mold.3mf"'} if parts[2].endswith('.3mf') else {}
                self.send(200,file.read_bytes(),ALLOWED[parts[2]],extra);return
        self.reply(404,{'error':'Not found'})
    def do_POST(self):
        if not self.authorized() or self.headers.get('X-Local-Token')!=TOKEN:self.reply(403,{'error':'刷新页面后重试'});return
        try:
            n=int(self.headers.get('Content-Length','0'))
            if not 0<n<=16384:raise ValueError('请求过大')
            payload=json.loads(self.rfile.read(n));specs=validate_specs(payload['specs']);mode=validate_mode(payload.get('hinge_mode','compact'))
            if self.path=='/api/dimensions':self.reply(200,dimensions(specs,mode=mode));return
            if self.path!='/api/generate':self.reply(404,{'error':'Not found'});return
            with LOCK:
                for d in JOBS.iterdir():
                    if d.is_dir() and time.time()-d.stat().st_mtime>86400:shutil.rmtree(d)
                job=secrets.token_hex(16)
                result=generate(specs,JOBS/job,slice_check=True,previews=True,mode=mode)
            self.reply(200,{'job':job,'result':result})
        except (ValueError,KeyError,TypeError) as e:self.reply(400,{'error':str(e)})
        except Exception as e:self.reply(500,{'error':str(e)})
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--port',type=int,default=45689);p.add_argument('--host',default='127.0.0.1');a=p.parse_args()
    if a.host not in ('127.0.0.1','localhost'):
        import os
        ACCESS=os.environ.get('BIT_ROLL_ACCESS_TOKEN')
        if not ACCESS or len(ACCESS)<24:p.error('LAN requires BIT_ROLL_ACCESS_TOKEN >=24 characters; use only on trusted LAN, not WAN.')
    print(f'http://{a.host}:{a.port}/',flush=True);ThreadingHTTPServer((a.host,a.port),Handler).serve_forever()
