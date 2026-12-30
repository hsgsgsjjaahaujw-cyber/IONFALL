#!/usr/bin/env python3
"""Slim a generated human character GLB for MX1 (lobby/preview).

Usage: optimize_character.py in.glb out.glb

The ara3dgen/MakeHuman exports are 11-16 MB and 115-137k triangles
(shoes alone 74k). This drops invisible surfaces (teeth/tongue/mouth/
eyelashes/skin-details/top-inside/shorts stitching), vertex-clusters
each clothing/body surface (averaging position/normal/UV and skin
weights, top-4 joints renormalised), downscales textures to <=512px
JPEG (alpha textures stay PNG), drops metallic-roughness textures,
and synthesises a fitted tank-top surface from the torso skin when
the export is shirtless, so suits can tint it. Skeleton, node tree
and Idle/Walk/Run animations are copied unchanged. Result: ~1.1 MB,
~24k triangles. Ship the output base64-encoded as
presentation/characters/human_*.b64 (the repo sync carries text only;
HumanCharacter decodes it at runtime via GLTFDocument).
"""
import json, struct, sys, io
import numpy as np
from PIL import Image

DROP = {"Loose shorts gathered stitching","Teeth","Tongue","Mouth","Eyelashes","Skin details","Top inside"}
CELL = {"Shoes":0.014,"Skin":0.008,"Top":0.016,"Knitted balaclava":0.008,
        "Hair":0.008,"Loose shorts fabric":0.008,
        "Loose shorts gathered stitching":0.006}
TEX_MAX = {"skin":512,"eyes":256,"eyebrows":128,"sneaker_black.png":512,
           "sneaker_black_normal":256,"tank":512,"tank_graphite_normal":256,
           "hair":256}
DT = {5126:'f4',5123:'u2',5125:'u4',5121:'u1',5122:'i2',5120:'i1'}
NCOMP = {'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}

def load(path):
    data=open(path,'rb').read()
    clen,_=struct.unpack('<II',data[12:20])
    g=json.loads(data[20:20+clen])
    off=20+clen
    blen,_=struct.unpack('<II',data[off:off+8])
    return g, data[off+8:off+8+blen]

def acc_data(g,binbuf,i):
    a=g['accessors'][i]; bv=g['bufferViews'][a['bufferView']]
    start=bv.get('byteOffset',0)+a.get('byteOffset',0)
    n=NCOMP[a['type']]
    arr=np.frombuffer(binbuf,dtype=DT[a['componentType']],
                      count=a['count']*n,offset=start).reshape(-1,n)
    return arr.copy()

def cluster(pos,nrm,uv,joints,weights,idx,cell,njoints):
    used=np.unique(idx)
    remap={v:i for i,v in enumerate(used.tolist())}
    p=pos[used]; nr=nrm[used]; u=uv[used]; j=joints[used]; w=weights[used]
    tri=np.array([remap[v] for v in idx.tolist()],dtype=np.int64).reshape(-1,3)
    if cell<=0:
        return p,nr,u,j,w,tri
    keys=np.floor(p/cell).astype(np.int64)
    # unique rows
    _,inv=np.unique(keys,axis=0,return_inverse=True)
    nc=inv.max()+1
    cnt=np.bincount(inv).astype(np.float64)
    def avg(a):
        out=np.zeros((nc,a.shape[1]))
        np.add.at(out,inv,a)
        return out/cnt[:,None]
    cp,cn,cu=avg(p),avg(nr),avg(u)
    ln=np.linalg.norm(cn,axis=1,keepdims=True); ln[ln==0]=1; cn=cn/ln
    wmat=np.zeros((nc,njoints))
    np.add.at(wmat,(np.repeat(inv,4),j.ravel().astype(int)),w.ravel())
    top=np.argsort(-wmat,axis=1)[:,:4]
    tw=np.take_along_axis(wmat,top,axis=1)
    s=tw.sum(1,keepdims=True); s[s==0]=1; tw=tw/s
    ctri=inv[tri]
    keep=(ctri[:,0]!=ctri[:,1])&(ctri[:,1]!=ctri[:,2])&(ctri[:,0]!=ctri[:,2])
    ctri=ctri[keep]
    # drop unused clusters
    usedc=np.unique(ctri)
    remapc=np.full(nc,-1); remapc[usedc]=np.arange(len(usedc))
    return (cp[usedc],cn[usedc],cu[usedc],top[usedc].astype(np.uint16),
            tw[usedc].astype(np.float32),remapc[ctri])

def process_image(name,raw):
    im=Image.open(io.BytesIO(raw))
    maxdim=256
    for k,v in TEX_MAX.items():
        if k in name: maxdim=v
    if max(im.size)>maxdim:
        im.thumbnail((maxdim,maxdim),Image.LANCZOS)
    has_alpha = im.mode in ("RGBA","LA") and im.getchannel("A").getextrema()[0]<250
    buf=io.BytesIO()
    if has_alpha:
        im.save(buf,"PNG",optimize=True); mime="image/png"
    else:
        im.convert("RGB").save(buf,"JPEG",quality=82); mime="image/jpeg"
    return buf.getvalue(),mime

def optimize(src,dst):
    g,binbuf=load(src)
    prims=g['meshes'][0]['primitives']
    a0=prims[0]['attributes']
    pos=acc_data(g,binbuf,a0['POSITION']).astype(np.float64)
    nrm=acc_data(g,binbuf,a0['NORMAL']).astype(np.float64)
    uv=acc_data(g,binbuf,a0['TEXCOORD_0']).astype(np.float64)
    joints=acc_data(g,binbuf,a0['JOINTS_0'])
    weights=acc_data(g,binbuf,a0['WEIGHTS_0']).astype(np.float64)
    njoints=len(g['skins'][0]['joints'])

    out_bin=bytearray(); accessors=[]; buffer_views=[]
    def add_blob(raw,target=None):
        while len(out_bin)%4: out_bin.append(0)
        off=len(out_bin); out_bin.extend(raw)
        bv={"buffer":0,"byteOffset":off,"byteLength":len(raw)}
        if target: bv["target"]=target
        buffer_views.append(bv)
        return len(buffer_views)-1
    def add_accessor(arr,ctype,atype,target=None,minmax=False):
        raw=np.ascontiguousarray(arr).tobytes()
        bv=add_blob(raw,target)
        a={"bufferView":bv,"componentType":ctype,"count":int(arr.shape[0]),"type":atype}
        if minmax:
            a["min"]=arr.min(0).tolist(); a["max"]=arr.max(0).tolist()
        accessors.append(a)
        return len(accessors)-1
    copied={}
    def copy_accessor(i):
        if i in copied: return copied[i]
        a=g['accessors'][i]
        arr=acc_data(g,binbuf,i)
        na=add_accessor(arr,a['componentType'],a['type'],
                        minmax=('min' in a))
        if a.get('normalized'): accessors[na]['normalized']=True
        copied[i]=na
        return na

    # materials / textures / images (kept prims only)
    kept=[]
    for p in prims:
        mat=g['materials'][p['material']]
        if mat['name'] in DROP: continue
        kept.append(p)
    synth_top = not any(g['materials'][p['material']]['name']=='Top' for p in kept)
    tex_map={}; img_map={}; textures=[]; images=[]
    def copy_texture(ti):
        if ti in tex_map: return tex_map[ti]
        tex=g['textures'][ti]; src_img=g['images'][tex['source']]
        if tex['source'] not in img_map:
            bv=g['bufferViews'][src_img['bufferView']]
            raw=binbuf[bv.get('byteOffset',0):bv.get('byteOffset',0)+bv['byteLength']]
            new_raw,mime=process_image(src_img.get('name',''),raw)
            nbv=add_blob(new_raw)
            images.append({"bufferView":nbv,"mimeType":mime,
                           "name":src_img.get('name','')})
            img_map[tex['source']]=len(images)-1
        nt={"source":img_map[tex['source']]}
        if 'sampler' in tex: nt['sampler']=tex['sampler']
        textures.append(nt); tex_map[ti]=len(textures)-1
        return tex_map[ti]
    mat_map={}; materials=[]
    for p in kept:
        mi=p['material']
        if mi in mat_map: continue
        m=json.loads(json.dumps(g['materials'][mi]))
        pbr=m.get('pbrMetallicRoughness',{})
        if 'baseColorTexture' in pbr:
            pbr['baseColorTexture']['index']=copy_texture(pbr['baseColorTexture']['index'])
        pbr.pop('metallicRoughnessTexture',None)  # roughnessFactor is enough
        if 'normalTexture' in m:
            m['normalTexture']['index']=copy_texture(m['normalTexture']['index'])
        if 'emissiveTexture' in m:
            m['emissiveTexture']['index']=copy_texture(m['emissiveTexture']['index'])
        materials.append(m); mat_map[mi]=len(materials)-1

    new_prims=[]; total_tris=0
    for p in kept:
        mat=g['materials'][p['material']]
        idx=acc_data(g,binbuf,p['indices']).ravel().astype(np.int64)
        cp,cn,cu,cj,cw,ctri=cluster(pos,nrm,uv,joints,weights,idx,
                                     CELL.get(mat['name'],0.0),njoints)
        total_tris+=len(ctri)
        print(f"  {mat['name']}: {len(idx)//3} -> {len(ctri)} tris, {len(cp)} verts")
        attrs={
          "POSITION":add_accessor(cp.astype(np.float32),5126,"VEC3",34962,True),
          "NORMAL":add_accessor(cn.astype(np.float32),5126,"VEC3",34962),
          "TEXCOORD_0":add_accessor(cu.astype(np.float32),5126,"VEC2",34962),
          "JOINTS_0":add_accessor(cj.astype(np.uint16),5123,"VEC4",34962),
          "WEIGHTS_0":add_accessor(cw.astype(np.float32),5126,"VEC4",34962),
        }
        flat=ctri.ravel()
        if len(cp)<65536:
            ii=add_accessor(flat.astype(np.uint16).reshape(-1,1),5123,"SCALAR",34963)
        else:
            ii=add_accessor(flat.astype(np.uint32).reshape(-1,1),5125,"SCALAR",34963)
        new_prims.append({"attributes":attrs,"indices":ii,
                          "material":mat_map[p['material']]})

    if synth_top:
        # Shirtless body: build a fitted tank top from the skin torso
        # triangles (dominant joint in spine/neck, waist..chest height),
        # pushed out along normals, as its own tintable "Top" surface.
        joint_names=[g['nodes'][j].get('name','') for j in g['skins'][0]['joints']]
        torso={i for i,n in enumerate(joint_names)
               if n in ('Spine','Spine1','Spine2','Neck','LeftShoulder','RightShoulder')}
        dom=joints[np.arange(len(joints)),np.argmax(weights,axis=1)]
        skin_prim=[p for p in kept if g['materials'][p['material']]['name']=='Skin'][0]
        sidx=acc_data(g,binbuf,skin_prim['indices']).ravel().astype(np.int64).reshape(-1,3)
        ok=np.array([all(dom[v] in torso and 1.0<pos[v][1]<1.52 for v in tri)
                     for tri in sidx])
        tidx=sidx[ok].ravel()
        cp,cn,cu,cj,cw,ctri=cluster(pos,nrm,uv,joints,weights,tidx,0.008,njoints)
        cp=cp+cn*0.014
        total_tris+=len(ctri)
        print(f"  Top (synthesized): {len(ctri)} tris, {len(cp)} verts")
        materials.append({"name":"Top","doubleSided":True,
            "pbrMetallicRoughness":{"baseColorFactor":[1,1,1,1],
            "metallicFactor":0,"roughnessFactor":0.9}})
        attrs={
          "POSITION":add_accessor(cp.astype(np.float32),5126,"VEC3",34962,True),
          "NORMAL":add_accessor(cn.astype(np.float32),5126,"VEC3",34962),
          "TEXCOORD_0":add_accessor(cu.astype(np.float32),5126,"VEC2",34962),
          "JOINTS_0":add_accessor(cj.astype(np.uint16),5123,"VEC4",34962),
          "WEIGHTS_0":add_accessor(cw.astype(np.float32),5126,"VEC4",34962),
        }
        flat=ctri.ravel()
        ii=add_accessor(flat.astype(np.uint16).reshape(-1,1),5123,"SCALAR",34963)
        new_prims.append({"attributes":attrs,"indices":ii,
                          "material":len(materials)-1})
    skins=[]
    for s in g['skins']:
        ns=dict(s)
        ns['inverseBindMatrices']=copy_accessor(s['inverseBindMatrices'])
        skins.append(ns)
    anims=[]
    for a in g['animations']:
        # Morph targets are dropped with the primitives above, so
        # "weights" channels must go too — Godot errors on them
        # ("Animation tried to animate weights, but mesh has no
        # weights") and GUT fails the load tests.
        keep=[c for c in a['channels'] if c['target']['path']!='weights']
        used=sorted({c['sampler'] for c in keep})
        remap={old:i for i,old in enumerate(used)}
        channels=[{"sampler":remap[c['sampler']],"target":c['target']}
                  for c in keep]
        na={"name":a['name'],"channels":channels,"samplers":[]}
        for i in used:
            s=a['samplers'][i]
            na['samplers'].append({"input":copy_accessor(s['input']),
                                   "output":copy_accessor(s['output']),
                                   "interpolation":s.get('interpolation','LINEAR')})
        anims.append(na)
    nodes=json.loads(json.dumps(g['nodes']))
    out={"asset":{"version":"2.0","generator":"MX1 character optimizer"},
         "scene":g.get('scene',0),"scenes":g['scenes'],"nodes":nodes,
         "meshes":[{"name":g['meshes'][0].get('name','character'),
                    "primitives":new_prims}],
         "skins":skins,"animations":anims,"materials":materials,
         "textures":textures,"images":images,
         "accessors":accessors,"bufferViews":buffer_views,
         "buffers":[{"byteLength":len(out_bin)}]}
    if 'samplers' in g: out['samplers']=g['samplers']
    js=json.dumps(out,separators=(',',':')).encode()
    while len(js)%4: js+=b' '
    while len(out_bin)%4: out_bin.append(0)
    out['buffers'][0]['byteLength']=len(out_bin)
    js=json.dumps(out,separators=(',',':')).encode()
    while len(js)%4: js+=b' '
    total=12+8+len(js)+8+len(out_bin)
    with open(dst,'wb') as f:
        f.write(struct.pack('<III',0x46546C67,2,total))
        f.write(struct.pack('<II',len(js),0x4E4F534A)); f.write(js)
        f.write(struct.pack('<II',len(out_bin),0x004E4942)); f.write(out_bin)
    print(dst,"bytes",total,"tris",total_tris)

optimize(sys.argv[1],sys.argv[2])
