import Cocoa
import SceneKit

// The corner centres stay fixed through all the horizontal courses.
// Offsetting just the radius keeps the glass, frames and neon concentric.
func lobby() {
    func course(_ base:CGFloat,_ height:CGFloat,_ radius:CGFloat,_ c:Int) {
        let path = NSBezierPath()
        for quadrant in 0..<4 {
            let cx:CGFloat = quadrant==0 || quadrant==3 ? 1.1 : -1.1
            let cy:CGFloat = quadrant<2 ? 3.77 : -3.77
            for k in 0...40 {
                let a = (CGFloat(quadrant)+CGFloat(k)/40)*CGFloat.pi/2
                let pt = NSPoint(x:cx+radius*cos(a),y:cy+radius*sin(a))
                if quadrant==0 && k==0 {path.move(to:pt)} else {path.line(to:pt)}
            }
        }
        path.close()
        let shape = SCNShape(path:path,extrusionDepth:height)
        shape.chamferRadius = min(0.009,height*0.15)
        add(shape,V(-6,base,0),c).eulerAngles.x = -.pi/2
    }
    for base:CGFloat in [0,3] {
        let lower:CGFloat = base==0 ? 0.48:0.84
        let upper:CGFloat = base==0 ? 2.56:2.28
        course(base,3,1.39,0xf8d6bb)
        course(base,lower,1.51,mint)
        course(base+lower,upper-lower,1.54,0x774836)
        course(base+lower-0.08,0.11,1.64,ivory)
        course(base+upper,0.11,1.69,ivory)
        course(base+upper+0.11,0.15,1.54,mint)
        course(base+upper+0.26,3-upper-0.26,1.52,0xffe6cd)
        for j in 1...5 {
            course(base+lower+CGFloat(j)*(upper-lower)/6,0.028,1.57,0xc49e74)
        }
        for s:CGFloat in [-1,1] {
            for j in 0...8 {
                let angle = CGFloat(j)*CGFloat.pi/16
                let x = -6+s*(1.1+1.555*sin(angle))
                let z = 3.77+1.555*cos(angle)
                rod(V(x,base+lower,z),V(x,base+upper,z),0.022,0xe2c5a0)
            }
        }
        for i in 0...17 {
            let z = 3.5-CGFloat(i)*0.38
            rod(V(-3.335,base+lower,z),V(-3.335,base+upper,z),0.021,ivory)
        }
        for z:CGFloat in [-2.05,0.53,2.98] {
            box(-3.32,base+1.5,z,0.18,2.92,0.4,0xffe6cd,0.085)
        }
    }
    for (h,d,r,c):(CGFloat,CGFloat,CGFloat,Int) in [
        (2.79,0.4,1.92,ivory),(2.81,0.055,1.96,pink),(3.04,0.06,1.96,pink),
        (3.16,0.06,1.94,mint),(5.83,0.17,1.61,ivory),(6,0.41,1.55,mint),
        (6.38,0.075,1.6,ivory),(6.45,0.018,1.405,0x705e56)] {
        course(h,d,r,c)
    }
    // Rounded vertical flutes rise above the terrace.
    for i in -2...2 {
        let x = -6+CGFloat(i)*0.41
        let h = 4.92-0.28*abs(CGFloat(i))
        box(x,3.16+h/2,5.33,0.48,h,0.68,0x8cd1bd,0.22)
        if abs(i)<2 {rod(V(x,3.82,5.69),V(x,3.11+h,5.69),0.034,pink)}
    }
}
