import math
INK="#2B2233"; TOP="#FFFFFF"; LEFT="#E9EDF2"; RIGHT="#C9CEDD"
# arrows per face in unit coords (4x4 grid): list of polylines; head at last point
FACES={
 'top':[[(0.18,0.78),(0.18,0.2),(0.6,0.2)],[(0.45,0.5),(0.82,0.5),(0.82,0.84)]],
 'left':[[(0.18,0.2),(0.68,0.2),(0.68,0.5)],[(0.82,0.5),(0.82,0.82),(0.3,0.82)],[(0.18,0.45),(0.18,0.84)]],
 'right':[[(0.18,0.84),(0.18,0.45),(0.5,0.45)],[(0.35,0.18),(0.82,0.18),(0.82,0.66)]],
}
def arrow(pts,w=0.1,h=0.22):
    (x1,y1),(x2,y2)=pts[-2],pts[-1]; d=math.hypot(x2-x1,y2-y1); ux,uy=(x2-x1)/d,(y2-y1)/d
    tipx,tipy=x2+ux*0.06,y2+uy*0.06; bx,by=tipx-ux*h,tipy-uy*h
    body=pts[:-1]+[(bx+ux*0.02,by+uy*0.02)]
    p=" ".join(f"{x:.3f},{y:.3f}" for x,y in body)
    hw=h*0.62
    tri=f"{tipx:.3f},{tipy:.3f} {bx-uy*hw:.3f},{by+ux*hw:.3f} {bx+uy*hw:.3f},{by-ux*hw:.3f}"
    return f'<polyline points="{p}" fill="none" stroke="{INK}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/><polygon points="{tri}" fill="{INK}" stroke="{INK}" stroke-width="0.02" stroke-linejoin="round"/>'
def cube(cx,cy,s,arrows=True):
    a=s*0.8660254
    T=(cx,cy-s);TR=(cx+a,cy-s/2);BR=(cx+a,cy+s/2);B=(cx,cy+s);BL=(cx-a,cy+s/2);TL=(cx-a,cy-s/2);C=(cx,cy)
    faces={'top':(TL,(a,-s/2),(a,s/2),TOP),'left':(TL,(a,s/2),(0,s),LEFT),'right':(C,(a,-s/2),(0,s),RIGHT)}
    out=[]
    r=0.06
    for k,(o,u,v,col) in faces.items():
        m=f"matrix({u[0]},{u[1]},{v[0]},{v[1]},{o[0]},{o[1]})"
        out.append(f'<g transform="{m}"><rect x="0" y="0" width="1" height="1" fill="{col}"/>')
        if arrows: out+= [arrow(p) for p in FACES[k]]
        out.append('</g>')
    edge=f'<path d="M{T[0]},{T[1]} L{TR[0]},{TR[1]} L{BR[0]},{BR[1]} L{B[0]},{B[1]} L{BL[0]},{BL[1]} L{TL[0]},{TL[1]} Z" fill="none" stroke="#B9BFD0" stroke-width="{s*0.012}" stroke-linejoin="round"/>'
    return "".join(out)+edge
def shadow(cx,cy,s,color):
    return f'<ellipse cx="{cx}" cy="{cy+s*1.06}" rx="{s*0.95}" ry="{s*0.17}" fill="{color}"/>'
def icon_svg(size=512,bg="#FF7A6B",shade="#E8655A",scale=0.36,rounded=0):
    s=size*scale; cx=size/2; cy=size*0.47
    r=f' rx="{rounded}"' if rounded else ''
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 {size} {size}"><rect width="{size}" height="{size}" fill="{bg}"{r}/>{shadow(cx,cy,s,shade)}{cube(cx,cy,s)}</svg>'
def fg_svg(size=432,scale=0.215):
    s=size*scale; cx=size/2; cy=size*0.48
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 {size} {size}">{shadow(cx,cy,s,"#E8655A")}{cube(cx,cy,s)}</svg>'
if __name__=="__main__":
    open('icon512.svg','w').write(icon_svg())
    open('icon_round.svg','w').write(icon_svg(rounded=112))
    open('fg432.svg','w').write(fg_svg())
    open('bg432.svg','w').write('<svg xmlns="http://www.w3.org/2000/svg" width="432" height="432"><rect width="432" height="432" fill="#FF7A6B"/></svg>')
