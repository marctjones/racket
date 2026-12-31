import http.server,subprocess,os
class H(http.server.BaseHTTPRequestHandler):
    def do(self):
        p,_,q=self.path.partition('?'); n=int(self.headers.get('Content-Length') or 0); body=self.rfile.read(n)
        env=dict(os.environ,GIT_PROJECT_ROOT='/home/user/t/p3/g',GIT_HTTP_EXPORT_ALL='1',PATH_INFO=p,QUERY_STRING=q,REQUEST_METHOD=self.command,CONTENT_TYPE=self.headers.get('Content-Type',''),CONTENT_LENGTH=str(n))
        o=subprocess.run(['git','http-backend'],input=body,env=env,capture_output=True).stdout
        h,_,b=o.partition(b'\r\n\r\n'); st=200; hs=[]
        for l in h.decode().split('\r\n'):
            k,_,v=l.partition(': ')
            if k=='Status': st=int(v[:3])
            else: hs.append((k,v))
        self.send_response(st); [self.send_header(*x) for x in hs]; self.send_header('Content-Length',str(len(b))); self.end_headers(); self.wfile.write(b)
    do_GET=do_POST=do
    def log_message(self,*a): pass
http.server.HTTPServer(('127.0.0.1',9478),H).serve_forever()
