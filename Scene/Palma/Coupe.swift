import SceneKit

// Transverse sections of the fastback, from tail to nose.
func coupe() {
    let paint = 0xffbb37, trim = 0x171622, chrome = 0xc6bfad
    func loft(_ stations: [(CGFloat,CGFloat,CGFloat,CGFloat,CGFloat)], _ c:Int) {
        // Catmull-Rom sections across the shoulders and along the wheelbase.
        typealias Point = SIMD3<Float>
        func spline(_ p:[Point]) -> [Point] {
            var samples = [Point]()
            for i in 0..<(p.count-1) {
                let a = p[max(0,i-1)], b = p[i], c = p[i+1], d = p[min(i+2,p.count-1)]
                for step in 0..<6 {
                    let t = Float(step)/6, u = 1-t
                    let linear = b*(1-t*t*(3-2*t)) + c*(t*t*(3-2*t))
                    let tangent = (c-a)*(t*u*u*0.5) - (d-b)*(u*t*t*0.5)
                    samples.append(linear+tangent)
                }
            }
            return samples+[p.last!]
        }
        let rows = stations.map { x,b,t,w,r -> [Point] in
            let hw = Float(w), ht = Float(t), shoulder = Float(r), low = Float(b)
            let a = Float(x)
            return spline([Point(a,low,-hw),Point(a,ht-0.109,-shoulder),Point(a,ht-0.019,-shoulder+0.065),Point(a,ht+0.031,0),Point(a,ht-0.019,shoulder-0.065),Point(a,ht-0.109,shoulder),Point(a,low,hw)])
        }
        let columns = rows[0].indices.map { j in spline(rows.map{$0[j]}) }
        let width = columns.count, count = columns[0].count
        var vertices = [V](), normals = [V](), indices = [Int32]()
        for i in 0..<count {
            for j in 0..<width {
                let p = columns[j][i]
                let du = columns[j][min(count-1,i+1)]-columns[j][max(i-1,0)]
                let dv = columns[min(width-1,j+1)][i]-columns[max(j-1,0)][i]
                let normal = simd_normalize(simd_cross(dv,du))
                vertices.append(V(p.x,p.y,p.z))
                normals.append(V(normal.x,normal.y,normal.z))
                if i>0 && j>0 {
                    let n = Int32(i*width+j), k = Int32(width)
                    indices += [n-k-1,n-k,n-1,n-1,n-k,n]
                }
            }
        }
        let geo = SCNGeometry(sources:[SCNGeometrySource(vertices:vertices),SCNGeometrySource(normals:normals)],elements:[SCNGeometryElement(indices:indices,primitiveType:.triangles)])
        let node = add(geo,V(),c,car)
        node.geometry!.firstMaterial!.isDoubleSided = true
    }
    loft([(-2.46,0.16,0.75,0.89,0.89),(-2.21,0.13,0.79,1,0.99),(-1.48,0.12,0.8,1,0.99),(0.88,0.12,0.7,1,0.99),(1.6,0.12,0.66,1,0.98),(2.38,0.14,0.51,0.94,0.91)],paint)
    loft([(-2.08,0.69,0.78,0.89,0.87),(-0.91,0.69,1.29,0.96,0.79),(0.11,0.67,1.27,0.96,0.78),(1.04,0.65,0.7,0.9,0.88)],0x142130)
    loft([(-1.02,1.19,1.29,0.77,0.73),(-0.45,1.22,1.39,0.79,0.74),(0.19,1.18,1.27,0.78,0.73)],paint)
    box(2.35,0.32,0,0.09,0.36,1.86,paint,0.04,car)
    box(2.4,0.265,0,0.06,0.12,1.86,trim,0.025,car)
    box(2.44,0.25,0,0.03,0.12,0.38,ivory,0,car)
    box(-2.28,0.85,0,0.24,0.07,1.89,trim,0.03,car)
    for s:CGFloat in [-1,1] {
        box(2.39,0.43,s*0.68,0.035,0.105,0.38,chrome,0.015,car)
        box(2.03,0.589,s*0.62,0.4,0.018,0.41,0xd69926,0,car).eulerAngles.z = -0.18
        box(0,0.34,s,4.47,0.054,0.046,trim,0.022,car)
        box(-0.55,0.61,s,0.22,0.045,0.02,trim,0,car)
        box(0.68,0.79,s*1.03,0.26,0.115,0.21,paint,0.055,car)
        for (x,y,w,a):(CGFloat,CGFloat,CGFloat,CGFloat) in [(-1.43,1,1.29,0.43),(0.55,0.98,1.1,-0.56),(-0.77,1,0.09,0)] {
            let n = box(x,y,s*0.877,w,w<0.1 ? 0.6 : 0.057,0.063,paint,0.015,car)
            n.eulerAngles.z = a
            n.eulerAngles.x = -s*0.24
        }
        for x:CGFloat in [-1.48,1.48] {
            for (r,d,c):(CGFloat,CGFloat,Int) in [(0.438,0.99,trim),(0.39,1.01,0x221f22),(0.264,1.03,chrome),(0.22,1.04,trim),(0.075,1.055,chrome)] {
                add(SCNCylinder(radius:r,height:0.15),V(x,0.24,s*d),c,car).eulerAngles.x = .pi/2
            }
            for i in 0..<8 {box(x,0.24,s*1.123,0.026,0.44,0.016,chrome,0,car).eulerAngles.z = CGFloat(i)*0.393}
        }
    }
}
