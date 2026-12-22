import Cocoa
import SceneKit
import CoreImage

typealias V = SCNVector3
let night = CommandLine.arguments.contains("night")
let scene = SCNScene(), root = scene.rootNode
guard let gpu = MTLCreateSystemDefaultDevice() else { fatalError("Palma requires a Metal device") }
let renderer = SCNRenderer(device: gpu, options: nil)
renderer.scene = scene
var seed: UInt64 = 42
func rand() -> CGFloat {
    seed = seed &* 6364136223846793005 &+ 1
    return CGFloat(seed >> 32)/4294967296
}
func color(_ c:Int) -> NSColor {
    NSColor(srgbRed:CGFloat(c>>16)/255,green:CGFloat(c>>8&255)/255,blue:CGFloat(c&255)/255,alpha:1)
}
var materials = [Int:SCNMaterial]()
func material(_ c:Int)->SCNMaterial {
    if let m = materials[c] {return m}
    let m = SCNMaterial()
    m.diffuse.contents = color(abs(c))
    m.lightingModel = .blinn
    if c < 0 {
        m.emission.contents = color(-c)
        m.emission.intensity = night ? 1.65 : 0.35
    }
    materials[c] = m
    return m
}
@discardableResult func add(_ geo:SCNGeometry,_ p:V,_ c:Int,_ parent:SCNNode = root)->SCNNode {
    geo.firstMaterial = material(c)
    let n = SCNNode(geometry:geo)
    n.position = p
    parent.addChildNode(n)
    return n
}
@discardableResult func box(_ x:CGFloat,_ y:CGFloat,_ z:CGFloat,_ w:CGFloat,_ h:CGFloat,_ d:CGFloat,_ c:Int,_ r:CGFloat = 0,_ parent:SCNNode = root)->SCNNode {
    add(SCNBox(width:w,height:h,length:d,chamferRadius:r),V(x,y,z),c,parent)
}
func rod(_ a:V,_ b:V,_ radius:CGFloat,_ c:Int) {
    let delta = SIMD3<Float>(Float(b.x-a.x),Float(b.y-a.y),Float(b.z-a.z))
    let n = add(SCNCylinder(radius:radius,height:CGFloat(length(delta))),V((a.x+b.x)/2,(a.y+b.y)/2,(a.z+b.z)/2),c)
    n.simdOrientation = simd_quatf(from:[0,1,0],to:normalize(delta))
}
let ivory = 0xffeed9, mint = 0xb4d9be, pink = -0xff297e, gold = -0xfa8644, glass = 0x254452
func light(_ p:V,_ c:Int,_ power:CGFloat,_ range:CGFloat = 0)->SCNNode {
    let n = SCNNode(), l = SCNLight()
    n.position = p
    l.type = range > 0 ? .omni : .ambient
    l.color = color(c)
    l.intensity = power
    l.attenuationStartDistance = 0
    l.attenuationEndDistance = range
    n.light = l
    root.addChildNode(n)
    return n
}
let _ = light(V(),night ? 0xb59ebd : 0xc9dcff,night ? 320 : 495)
let sun = light(V(-14,16,12),night ? 0x979eff : 0xffce9d,night ? 300 : 1150)
sun.look(at:V())
sun.light!.type = .directional
sun.light!.castsShadow = true
sun.light!.orthographicScale = 24
sun.light!.shadowMapSize = CGSize(width:4096,height:4096)
sun.light!.shadowRadius = 4
sun.light!.shadowColor = NSColor.black.withAlphaComponent(0.9)
let cam = SCNNode(), lens = SCNCamera()
cam.camera = lens
cam.position = V(21,24,37)
cam.look(at:V(1,1.45,1))
lens.usesOrthographicProjection = true
lens.orthographicScale = 8.1
lens.wantsHDR = true
lens.wantsExposureAdaptation = false
lens.bloomThreshold = 0.73
lens.bloomIntensity = night ? 1.15 : 0.16
lens.bloomBlurRadius = 24
lens.screenSpaceAmbientOcclusionIntensity = 1.5
lens.screenSpaceAmbientOcclusionRadius = 0.7
root.addChildNode(cam)
renderer.pointOfView = cam

// Street grid and scored concrete
let street = box(0,-0.26,0,100,0.2,100,0x343344)
for i in -8...8 {
    let t = CGFloat(i)*4
    box(t,-0.15,11,2,0.01,0.12,ivory)
    for x:CGFloat in [12,12.25] {box(x,-0.15,t,0.09,0.01,4,0xeeb354)}
}
for x in -6...4 {for z in -5...3 {
    box(CGFloat(x)*2,-0.09,CGFloat(z)*2,1.995,0.18,1.995,0xd5bdac,0.025)
}}
for i in -4...4 {
    let x = CGFloat(i)*6
    box(x,3,-15,5.98,6,6,i%2 == 0 ? mint : 0xe39684)
    for y:CGFloat in [1.6,4.6] {box(x,y,-11.98,4,1.6,0.1,night ? -0x874c31 : glass)}
}
// Opposite sidewalks
box(18,-0.09,0,7,0.18,70,0xb69784)
box(0,-0.09,17,29,0.18,6,0xb69784)
for x:CGFloat in [-2.9,0.1,3.1,5.8] {
    rod(V(x,0,-2.6),V(x,3,-2.6),0.065,ivory)
}
for (x,z):(CGFloat,CGFloat) in [(-10,4),(-3,6),(7,-2),(8,5),(16,1)] {
    add(SCNCylinder(radius:0.68,height:0.36),V(x,0.18,z),0xcc7958)
    for i in 0..<24 {
        let a = CGFloat(i)*0.262
        rod(V(x,0.32,z),V(x+0.67*cos(a),0.54+0.45*rand(),z+0.67*sin(a)),0.075,0x527733)
    }
}
// Courtyard wings
for y:CGFloat in [1.5,4.5] {
    box(0,y,-6,16,3,4,mint)

    for i in 0...3 {
        let x = CGFloat(i)*2.72-2
        box(x,y-0.28,-3.95,1,2.4,0.12,0x337d82)
        box(x+0.33,y-0.4,-3.85,0.09,0.09,0.1,ivory)
        box(x+1.43,y,-3.93,1.55,1.45,0.14,i != 1 ? 0x774836 : glass)
        for k in -4...4 {box(x+1.43,y+CGFloat(k)*0.16,-3.83,1.58,0.035,0.09,ivory)}
        box(x-0.62,y+0.45,-3.8,0.16,0.34,0.21,gold,0.06)
    }
}
lobby()
for y:CGFloat in [3,6] {
    box(0,y,-5.35,16.4,0.22,5.85,ivory,0.08)
}
let sign = SCNText(string:"P A L M A",extrusionDepth:0.12)
sign.font = NSFont.systemFont(ofSize:1,weight:.ultraLight)
sign.flatness = 0.01
let letters = add(sign,V(-6,3.74,5.87),pink)
letters.geometry!.firstMaterial = material(night ? -0xff6ca9 : pink)
letters.scale = V(0.8,1.1,1)
let (lo,hi) = letters.boundingBox
letters.pivot = SCNMatrix4MakeTranslation((lo.x+hi.x)/2,(lo.y+hi.y)/2,0)
for i in 0...22 {box(CGFloat(i)*0.5-3,3.56,-2.5,0.04,1,0.04,ivory)}
for i in 0...3 {box(2.5,3.3+CGFloat(i)*0.25,-2.5,11,0.04,0.04,ivory)}
for i in 0...15 {
    let z = 3.6-CGFloat(i)*0.39, h = CGFloat(i+1)*0.19
    box(6.8,h/2,z,1.65,h,0.4,0xc5aa93)
    for x:CGFloat in [6,7.6] {box(x,h+0.48,z,0.04,1,0.04,ivory)}
}
for x:CGFloat in [6,7.6] {rod(V(x,1.17,3.6),V(x,4.02,-2.25),0.05,ivory)}
// Pool and coping
box(1.35,0.04,1.85,7.3,0.1,6,ivory)
box(1.35,0.1,1.85,6.8,0.06,5.5,0x186676)
let pool = box(1.35,0.14,1.85,6.6,0.04,5.3,-0x089d94)
for x:CGFloat in [0,0.7] {
    rod(V(x,0,4.72),V(x,0.7,4.72),0.04,ivory)
    rod(V(x,0.7,4.72),V(x,0.7,4.14),0.04,ivory)
    rod(V(x,0.7,4.14),V(x,0.14,4.14),0.04,ivory)
}
if night {
    _ = light(V(-5,3.4,6.4),0xff1464,40,5)
    _ = light(V(1,1,2),0x10ffe6,48,5)
    _ = light(V(2,4.7,-3),0xffad5a,85,7)
    _ = light(V(-2,2,2),0xffad65,12,4)
}
// Curved palm fronds with separate leaflets
func palm(_ x:CGFloat,_ z:CGFloat,_ h:CGFloat) {
    for i in 0..<30 {
        let t = CGFloat(i)/30
        rod(V(x+t*t,h*t,z),V(x+pow(t+1/30,2),h*(t+1/30),z),0.2-t*0.08,i%2==0 ? 0x735448 : 0x654739)
    }
    for j in 0..<23 {
        let a = CGFloat(j)*2.4, l = 1.95+rand()*1.45, rise = rand()*3.4
        var vertices = [V]()
        func point(_ t:CGFloat,_ side:CGFloat)->V {
            V(x+1+l*t*cos(a)-side*sin(a),h+sin(t*2.65)*1.32+(rise-2.4)*t-abs(side)*0.94,z+l*t*sin(a)+side*cos(a))
        }
        for i in 0..<32 {
            let t = CGFloat(i)/32
            for s:CGFloat in [-1,1] {
                let w = s*(0.09+0.39*sin(.pi*t))*(0.66+rand()*0.59)
                vertices += [point(t,0),point(t+0.032,0),point(t+0.035+rand()*0.08,w)]
            }
        }
        let mesh = SCNGeometry(sources:[SCNGeometrySource(vertices:vertices)],elements:[SCNGeometryElement(indices:(0..<vertices.count).map{Int32($0)},primitiveType:.triangles)])
        let leaf = add(mesh,V(),[0x32603a,0x587a36,0x224c31,0x84933d][j%4])
        leaf.geometry!.firstMaterial!.isDoubleSided = true
    }
}
for (x,z,h):(CGFloat,CGFloat,CGFloat) in [(-10,4,9),(-2.1,6.8,7.7),(7,-2,8),(8.25,3.8,7.6),(-11,-7,10),(0,-10,10),(6,-10,9),(17,1,8),(17,14,6),(-6,18,3.4)] {palm(x,z,h)}
facade()
garden()
for i in 0...34 {
    let x = CGFloat(i)*0.3-2.3
    box(x,0.42,6.65,0.14,0.84,0.18,ivory)
}
for y:CGFloat in [0.12,0.45,0.84] {box(2.8,y,6.65,10.4,0.13,0.2,ivory)}
// Coupe
let car = SCNNode()
root.addChildNode(car)
car.position = V(-4.5,0,8.5)
let yellow = 0xffb013
coupe()
// Static water caustics and reflected light in world coordinates.
func surface(_ node:SCNNode,_ code:String) {
    let m = node.geometry!.firstMaterial!.copy() as! SCNMaterial
    node.geometry!.firstMaterial = m
    m.shaderModifiers = [.fragment: """
    #pragma body
    float2 p = (scn_frame.inverseViewTransform * float4(_surface.position,1.0)).xz;
    float grain = fract(sin(dot(floor(p*95.0),float2(42.34,11.74)))*4135.72);
    \(code)
    """]
}
surface(pool,"""
float2 w = p*float2(5.0,8.0)+1.2*sin(p.yx*3.5)+0.36*cos(p*13.6);
for(int i=0;i<3;i++) w += 0.7*sin(w.yx*1.5+float(i));
float f = abs(sin(w.x)+cos(w.y)+0.5*sin(w.x+w.y));
float bulbs = exp(-2.1*length(float2(cos((p.x-0.05)*1.208),p.y+0.71)));
_output.color.rgb += float3(0.64,1.0,0.83)*bulbs*\(night ? "2.35":"0.28");
float edge = min(3.3-abs(p.x-1.35),2.65-abs(p.y-1.85));
_output.color.rgb *= 0.43+0.12*sin(p.x*0.86)+0.16*grain+0.35*exp(-f*6.0);
_output.color.rgb += float3(0.28,0.46,0.42)*exp(-f*14.0)*smoothstep(0.0,0.6,edge);
""")
surface(street,"""
float stripe = sin(p.x*30.0+p.y*30.0+sin(p.y*48.0))+grain;
float glow = exp(-abs(p.x+6.0-(p.y-6.0)*0.65+stripe*0.31)*0.92);
_output.color.rgb *= 0.55+grain*0.9;
_output.color.rgb += float3(1.0,0.024,0.22)*glow*grain*\(night ? "0.58":"0.02");
""")
// Parapets, vents and condenser units
box(0,6.12,-5.4,16,0.05,5.35,0x8d827c)

for z:CGFloat in [-8.1,-2.6] {box(0,6.28,z,16.3,0.38,0.16,ivory)}


for x:CGFloat in [-6,-1,1.2,5] {
    let z:CGFloat = x == -6 ? 1 : -5
    box(x,x == -6 ? 6.86 : 6.55,z,1.6,0.8,1.5,0xb1aca1,0.08)
    add(SCNCylinder(radius:0.54,height:0.07),V(x,x == -6 ? 7.27 : 6.96,z),glass)
    for i in -3...3 {box(x,(x == -6 ? 6.86 : 6.55)+CGFloat(i)*0.08,z+0.76,1.35,0.035,0.02,glass)}
}
for x:CGFloat in [2.8,4.1] {
    box(x,0.24,-1.6,0.9,0.16,1.9,ivory,0.06)
    box(x,0.54,-2.23,0.9,0.14,0.83,mint).eulerAngles.x = 0.72
    for z:CGFloat in [-2.3,-0.85] {box(x,0.14,z,0.85,0.25,0.06,ivory)}
}
rod(V(1.6,0,-1.6),V(1.6,2.55,-1.6),0.045,ivory)
for i in 0..<16 {
    let a = CGFloat(i)*CGFloat.pi/8, b = a+CGFloat.pi/8
    let v = [V(1.6,2.65,-1.6),V(1.6+1.4*cos(a),2.13,-1.6+1.4*sin(a)),V(1.6+1.4*cos(b),2.13,-1.6+1.4*sin(b))]
    let g = SCNGeometry(sources:[SCNGeometrySource(vertices:v)],elements:[SCNGeometryElement(indices:[Int32(0),2,1],primitiveType:.triangles)])
    add(g,V(),i%2==0 ? ivory : yellow).geometry!.firstMaterial!.isDoubleSided = true
}

details()
try landscaping()
let size = CGSize(width:2560,height:1600)
finishes()
glazing()
wetPass(size:size)
scannedSurfaces()
bakeDeck()
let frame = renderer.snapshot(atTime:0,with:size,antialiasingMode:.multisampling4X)
let source = CIImage(data:frame.tiffRepresentation!)!
let rect = source.extent
let mask = CIFilter(name:"CILinearGradient",parameters:["inputColor0":CIColor.black,"inputColor1":CIColor.white,"inputPoint0":CIVector(x:0,y:1010),"inputPoint1":CIVector(x:0,y:1580)])!.outputImage!
let lower = mask.transformed(by:CGAffineTransform(a:1,b:0,c:0,d:-1,tx:0,ty:1410))
let gradient = mask.applyingFilter("CIMaximumCompositing",parameters:[kCIInputBackgroundImageKey:lower]).cropped(to:rect)
let focused = source.clampedToExtent().applyingFilter("CIMaskedVariableBlur",parameters:["inputMask":gradient,"inputRadius":8]).cropped(to:rect)
let result = focused.applyingFilter("CIBloom",parameters:["inputRadius":14,"inputIntensity":night ? 0.17 : 0.10]).cropped(to:rect)
    .applyingFilter("CIColorControls",parameters:["inputContrast":1.006,"inputSaturation":0.91])
let context = CIContext(mtlDevice:gpu)
try context.writePNGRepresentation(of:result,to:URL(fileURLWithPath:"Renders/Palma-\(night ? "night":"day").png"),format:.RGBA8,colorSpace:CGColorSpace(name:CGColorSpace.sRGB)!)
print(gpu.name,rect)
