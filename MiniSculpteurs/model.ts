export type V=[number,number,number]
export const palette=['#21bda9','#ff875b','#382c52','#fff6da','#ffc93f','#ac83f6','#ef5186','#538be9','#9bc950']
export type Part={k:number,c:number,a:number,b:number,s:V,r:number,mirror:boolean,hole?:boolean,brush?:V[]}
export type Toy={parts:Part[],name:string,height:number,slots:number[]}
export const piece=(k:number,c:number,a=0,b=0,mirror=false):Part=>({k,c,a,b,s:[1,1,1],r:0,mirror})
export function start():Toy{return {parts:[piece(0,0),piece(6,1,0,1.57),piece(12,2,.38,.12,true)],name:'',height:60,slots:palette.map((_,i)=>i+1)}}
export const group=(p:Part)=>Math.floor(p.k/6)
const sizes:V[]=[[15,13,17],[14,12,13],[2.65,2.4,3.3],[5,2,1.8],[4,3,7],[3,3,6],[4,5,9],[5,6,6],[4,8,4],[8,3,9],[11,10,5],[12,11,4],[13,4,13],[4,6,6],[6,6,6]]
export type Shape={p:Part,id:number,o:V,d:V,angle:number,rank:number}
export function layout(t:Toy,factor=1){
 const result:Shape[]=[]
 t.parts.forEach((p,id)=>{
 const g=group(p),v=p.k%6, min=(g===6||g===7?2.65:1.28)
 const d=sizes[g].map((x,i)=>Math.max(min,x*p.s[i]*factor*[[1,1,1],[1.14,1,.81],[.84,.93,1.24],[1.13,1.06,1],[1,.85,1.12],[1.16,.94,.94]][v][i])) as V
 const host=( [2,3,4,5,10,11].includes(g)&&result.find(x=>group(x.p)===1))||result[0]
 for(const sign of p.mirror?[1,-1]:[1]){
 const a=p.a*sign,b=p.b
 let o:V=[0,0,d[2]+2]
 if(host){
 const n=[Math.sin(a)*Math.cos(b),-Math.cos(a)*Math.cos(b),Math.sin(b)]
 const depth=Math.min(...d)
 const surface=point(host,n as V)
 o=surface.map((x,i)=>x+n[i]*Math.max(0,depth-1.6)*.66) as V
 if(g===7)o[2]=Math.max(o[2],d[2]+.35)
 }
 result.push({p,id,d,o,angle:(p.r*sign+(g===6?-a*.25:0)),rank:[2,3].includes(g)?2:g<2?0:1})
 }
 })
 return result
}
export function point(sh:Shape,v:V):V{
 const {p,d,o,angle}=sh
 let [x,y,z]=v
 const g=group(p),j=p.k%6
 if(j===3||g===13){const q=(x:number)=>Math.sign(x)*Math.abs(x)**.6;x=q(x);y=q(y);z=q(z)}
 const taper=g===5?.49:j===4?.27:j===5?-.23:0
 x*=1-taper*z;y*=1-taper*z
 if(g===3)z+=x*x*(j===1?-1:1)
 if(g===11)z+=.42*Math.cos(5*Math.atan2(x,y))*(x*x+y*y)
 for(const [u,w,h] of p.brush||[]){const f=h*Math.exp(-4*((x-u)**2+(z-w)**2));y*=1+f}
 const c=Math.cos(angle),s=Math.sin(angle)
 return [o[0]+x*d[0]*c+z*d[2]*s,o[1]+y*d[1],o[2]-x*d[0]*s+z*d[2]*c]
}
