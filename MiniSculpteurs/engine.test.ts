import init from 'manifold-3d'
import {expect,test} from 'vitest'
import {strFromU8,unzipSync} from 'fflate'
import {make} from './engine'
import {start} from './model'
const lib=await init()
lib.setup()
test('corps tête yeux',()=>{
 const r=make(lib,start())
 expect(r.dims[2]).toBeCloseTo(60,1)
 expect(r.volume).toBeGreaterThan(0)
 expect(r.colors.length).toBe(3)
 expect(strFromU8(unzipSync(r.mf)['3D/3dmodel.model'])).toContain('<components>')
 expect(new DataView(r.stl.buffer).getUint32(80,true)*50+84).toBe(r.stl.length)
})
