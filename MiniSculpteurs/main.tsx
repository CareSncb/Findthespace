import {createRoot} from 'react-dom/client'
import {Canvas} from '@react-three/fiber'
import {useState} from 'react'
import {start,layout,palette} from './model'
function App(){
 const [toy,set]=useState(start)
 return <><Canvas style={{height:'70vh'}} camera={{position:[0,-100,33],up:[0,0,1],fov:48,onUpdate:(c:import("three").Camera)=>c.lookAt(0,0,30)}}><ambientLight intensity={2}/><directionalLight position={[30,-40,70]} intensity={3}/>{layout(toy).map(({o,d,p},i)=><mesh key={i} position={o} scale={d} onClick={()=>{p.c=(p.c+1)%9;set({...toy})}}><sphereGeometry/><meshStandardMaterial color={palette[p.c]}/></mesh>)}</Canvas><button onClick={()=>{const w=new Worker(new URL('./worker.ts',import.meta.url),{type:'module'});w.onmessage=e=>{const a=document.createElement('a');a.download='mini.3mf';a.href=URL.createObjectURL(new Blob([e.data.mf]));a.click();w.terminate()};w.postMessage(toy)}}>3MF</button></>
}
createRoot(document.getElementById('root')!).render(<App/>)
