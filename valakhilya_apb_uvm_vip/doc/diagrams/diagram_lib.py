
import os, html
OUT="/rool-drive/valakhila_vip_project/project/valakhilya_apb_uvm_vip/doc/diagrams"
STY={"container":("#f8fafc","#94a3b8","4,3","1.2"),"agent":("#eef4fc","#4a76b8","0","1.4"),
"comp":("#ffffff","#5b6b82","0","1.2"),"config":("#fdf7e6","#c9a227","0","1.2"),
"check":("#edf7ee","#3f8a52","0","1.2"),"reg":("#f4eefc","#7b57a8","0","1.2"),"decision":("#fff7ed","#c2741a","0","1.4"),
"iface":("#e6f6f6","#2f8f8f","0","1.4"),"dut":("#f8fafc","#64748b","5,3","1.2"),
"title":("#ffffff","#ffffff","0","0")}
def esc(t): return html.escape(t)
def wrap(label,n=26):
    out=[]
    for part in label.split("|"):
        words=part.split(); line=""
        for w in words:
            if len(line)+len(w)+1>n and line: out.append(line); line=w
            else: line=(line+" "+w).strip()
        if line: out.append(line)
    return out
class Dia:
    def __init__(s,title,w,h):
        s.t=title; s.w=w; s.h=h; s.nodes={}; s.edges=[]; s.extra=[]; s.straight=False
    def box(s,id,x,y,w,h,label,kind="comp",sub="",fs=11.5):
        s.nodes[id]=(x,y,w,h,label,kind,sub,fs); return s
    def edge(s,a,b,label="",dash=False):
        s.edges.append((a,b,label,dash)); return s
    def label(s,x,y,text,fs=12,anchor="start",bold=False,color="#334155"):
        s.extra.append(('text',x,y,text,fs,anchor,bold,color)); return s

    def drawio(s):
        cells=[]
        for nid,(x,y,w,h,label,kind,sub,fs) in s.nodes.items():
            f,st,_,_=STY[kind]
            lab=label.split("|")[0]+(("<br>"+sub) if sub else "")
            lab=lab.replace("&","&amp;").replace("<","&lt;").replace(">","&gt;").replace("&lt;br&gt;","<br>")
            cells.append(f'<mxCell id="{nid}" value="{lab}" style="rounded=1;whiteSpace=wrap;html=1;fillColor={f};strokeColor={st};" vertex="1"><mxGeometry x="{x}" y="{y}" width="{w}" height="{h}" as="geometry"/></mxCell>')
        for i,(a,b,lab,dash) in enumerate(s.edges):
            if a not in s.nodes or b not in s.nodes: continue
            cells.append(f'<mxCell id="e{i}" value="{lab}" style="edgeStyle=orthogonalEdgeStyle;rounded=1;html=1;endArrow=block;{"dashed=1;" if dash else ""}" edge="1" parent="1" source="{a}" target="{b}"><mxGeometry relative="1" as="geometry"/></mxCell>')
        return ('<mxfile host="app.diagrams.net"><diagram name="'+s.t+'"><mxGraphModel dx="1400" dy="900" grid="1" gridSize="10" page="1" pageWidth="'
                +str(s.w)+'" pageHeight="'+str(s.h)+'"><root><mxCell id="0"/><mxCell id="1" parent="0"/>'
                +"".join(cells)+'</root></mxGraphModel></diagram></mxfile>')
    def svg(s):
        fill,stroke,dash,sw=STY["title"]
        p=[f'<svg xmlns="http://www.w3.org/2000/svg" width="{s.w}" height="{s.h}" viewBox="0 0 {s.w} {s.h}" font-family="Helvetica,Arial,sans-serif">',
           '<defs><marker id="arw" markerWidth="9" markerHeight="9" refX="8" refY="4.5" orient="auto"><path d="M0,0 L9,4.5 L0,9 z" fill="#64748b"/></marker></defs>',
           f'<rect width="{s.w}" height="{s.h}" fill="#ffffff"/>',
           f'<text x="{s.w/2}" y="30" text-anchor="middle" font-size="17" font-weight="600" fill="#1f2733">{esc(s.t)}</text>',
           f'<line x1="24" y1="44" x2="{s.w-24}" y2="44" stroke="#e6eaf0" stroke-width="1"/>']
        for a,b,lab,dash in s.edges:
            if a not in s.nodes or b not in s.nodes: continue
            if s.straight:
                ax,ay,aw,ah,_,_,_,_=s.nodes[a]; bx,by,bw,bh,_,_,_,_=s.nodes[b]
                acx,acy=ax+aw/2,ay+ah/2; bcx,bcy=bx+bw/2,by+bh/2
                dx,dy=bcx-acx,bcy-acy
                if abs(dx)*ah > abs(dy)*aw:
                    x1,y1=(ax+aw,acy) if dx>0 else (ax,acy); x2,y2=(bx,bcy) if dx>0 else (bx+bw,bcy)
                else:
                    x1,y1=(acx,ay+ah) if dy>0 else (acx,ay); x2,y2=(bcx,by) if dy>0 else (bcx,by+bh)
                p.append(f'<line x1="{x1:.0f}" y1="{y1:.0f}" x2="{x2:.0f}" y2="{y2:.0f}" stroke="#64748b" stroke-width="1.2" {"stroke-dasharray=\"4,3\"" if dash else ""} marker-end="url(#arw)"/>')
                if lab:
                    p.append(f'<text x="{(x1+x2)/2:.0f}" y="{(y1+y2)/2-6:.0f}" text-anchor="middle" font-size="10" fill="#64748b" stroke="#ffffff" stroke-width="3" paint-order="stroke">{esc(lab)}</text>')
                continue
            ax,ay,aw,ah,_,_,_,_=s.nodes[a]; bx,by,bw,bh,_,_,_,_=s.nodes[b]
            acx,acy=ax+aw/2,ay+ah/2; bcx,bcy=bx+bw/2,by+bh/2
            # choose anchor side
            if abs(bcx-acx) > abs(bcy-acy):
                if bcx>acx: x1,y1,x2,y2 = ax+aw,acy,bx,bcy
                else: x1,y1,x2,y2 = ax,acy,bx+bw,bcy
                mx=(x1+x2)/2; pts=[(x1,y1),(mx,y1),(mx,y2),(x2,y2)]
            else:
                if bcy>acy: x1,y1,x2,y2 = acx,ay+ah,bcx,by
                else: x1,y1,x2,y2 = acx,ay,bcx,by+bh
                my=(y1+y2)/2; pts=[(x1,y1),(x1,my),(x2,my),(x2,y2)]
            d="M"+" L".join(f"{px:.1f},{py:.1f}" for px,py in pts)
            p.append(f'<path d="{d}" fill="none" stroke="#64748b" stroke-width="1.2" {"stroke-dasharray=\"4,3\"" if dash else ""} marker-end="url(#arw)"/>')
            if lab:
                p.append(f'<text x="{(x1+x2)/2:.0f}" y="{(y1+y2)/2-6:.0f}" text-anchor="middle" font-size="10" fill="#64748b" stroke="#ffffff" stroke-width="3" paint-order="stroke">{esc(lab)}</text>')
        for (x,y,w,h,label,kind,sub,fs) in s.nodes.values():
            fill,stroke,dash,sw=STY[kind]
            da=f' stroke-dasharray="{dash}"' if dash else ""
            p.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="8" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"{da}/>')
            lines=wrap(label, 30 if w<330 else 40)
            if sub: lines+=wrap(sub, 40)
            total=len(lines)
            start=y+h/2-(total-1)*(fs+3)/2+fs*0.35
            for i,ln in enumerate(lines):
                weight="600" if i==0 else "400"; size=fs if i==0 else fs-1.2
                col="#1f2733" if i<len(wrap(label,30 if w<330 else 40)) else "#64748b"
                p.append(f'<text x="{x+w/2:.0f}" y="{start+i*(fs+3):.1f}" text-anchor="middle" font-size="{size}" font-weight="{weight}" fill="{col}">{esc(ln)}</text>')
        for e in s.extra:
            if e[0]=="text":
                _,x,y,t,fs,anchor,bold,color=e
                p.append(f'<text x="{x}" y="{y}" text-anchor="{anchor}" font-size="{fs}" font-weight="{"600" if bold else "400"}" fill="{color}">{esc(t)}</text>')
        p.append("</svg>")
        return "\n".join(p)
def save(d,name):
    os.makedirs(OUT+"/svg",exist_ok=True)
    open(f"{OUT}/svg/{name}.svg","w").write(d.svg())
    open(f"{OUT}/drawio_src/{name}.drawio","w").write(d.drawio())
    return f"{OUT}/svg/{name}.svg"

