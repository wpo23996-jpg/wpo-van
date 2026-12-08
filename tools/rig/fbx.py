import sys, struct, zlib, numpy as np
def parse(path, want):
    b=open(path,'rb').read(); ver=struct.unpack('<I',b[23:27])[0]; out={}
    w=8 if ver>=7500 else 4; hf='<QQQ' if ver>=7500 else '<III'
    def node(o, depth, pathn):
        end,npr,pl=struct.unpack(hf,b[o:o+3*w]); o+=3*w
        if end==0: return 0
        nl=b[o]; name=b[o+1:o+1+nl].decode('latin1'); o+=1+nl
        full=pathn+'/'+name; p=o
        if name in want:
            vals=[]
            for _ in range(npr):
                t=chr(b[p]); p+=1
                if t in 'difl':
                    n,enc,cl=struct.unpack('<III',b[p:p+12]); p+=12
                    raw=b[p:p+cl]; p+=cl
                    if enc: raw=zlib.decompress(raw)
                    vals.append(np.frombuffer(raw,dtype={'d':'<f8','i':'<i4','f':'<f4','l':'<i8'}[t]))
                elif t in 'SR':
                    n=struct.unpack('<I',b[p:p+4])[0]; vals.append(b[p+4:p+4+n]); p+=4+n
                else:
                    sz={'Y':2,'C':1,'I':4,'F':4,'D':8,'L':8}[t]; vals.append(b[p:p+sz]); p+=sz
            out.setdefault(full,[]).append(vals)
        o+=pl
        while o<end-(3*w+1)+0 and o<end:
            if b[o:o+3*w+1]==b'\0'*(3*w+1): break
            e=node(o,depth+1,full)
            if e==0: break
            o=e
        return end
    o=27
    while o<len(b)-200:
        e=node(o,0,'')
        if e==0: break
        o=e
    return out
if __name__=='__main__':
    r=parse(sys.argv[1],{'Vertices','PolygonVertexIndex','UV','UVIndex','MappingInformationType','ReferenceInformationType'})
    for k,v in r.items():
        for x in v: print(k,[ (a.shape if hasattr(a,'shape') else a[:30]) for a in x])
    np.savez(sys.argv[2], v=[x for k,v in r.items() if k.endswith('/Vertices') for x in v][0][0], pi=[x for k,v in r.items() if k.endswith('/PolygonVertexIndex') for x in v][0][0], uv=[x for k,v in r.items() if k.endswith('LayerElementUV/UV') for x in v][0][0], uvi=[x for k,v in r.items() if k.endswith('/UVIndex') for x in v][0][0])
