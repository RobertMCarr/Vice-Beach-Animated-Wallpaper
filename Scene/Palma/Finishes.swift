import Cocoa
import SceneKit

// Project the below-ground camera pass onto each wet surface. Reflected
// camera Y is inverted, so Metal's top-left texture coordinates need no flip.
func wetPass(size: CGSize) {
    let ground = root.childNodes.filter { $0.geometry is SCNBox && ($0.position.y < 0 || $0 === pool) }
    let view = cam.transform
    ground.forEach { $0.isHidden = true }
    cam.position = V(21,-24,37)
    cam.look(at:V(1,-1.45,1))
    scene.background.contents = color(night ? 0x3d3863 : 0xffe2ba)
    let reflection = renderer.snapshot(atTime:0,with:size,antialiasingMode:.multisampling2X)
    cam.transform = view
    ground.forEach { $0.isHidden = false }
    for node in ground {
        guard let m = node.geometry?.firstMaterial, m.shaderModifiers?[.fragment]?.contains("mirrorMap") != true else {continue}
        let water = node === pool
        let road = node === street
        let old = (water || road ? m.shaderModifiers?[.fragment] : nil) ?? """
        #pragma body
        float2 p = (scn_frame.inverseViewTransform * float4(_surface.position,1)).xz;
        float grain = fract(sin(dot(floor(p*130),float2(22.3,64.2)))*4172.1);
        """
        m.shaderModifiers = [.fragment: """
        #pragma arguments
        texture2d<float> mirrorMap;
        \(old)
        float4 clip = scn_frame.projectionTransform * float4(_surface.position,1);
        float2 uv = clip.xy * 0.5 + 0.5;
        float ripple = sin(p.x*15+p.y*34+sin(p.x*32))+0.5*cos(p.y*93+p.x*53);
        float patch = sin(p.x*2.8+cos(p.y*3))+cos(p.y*3.6+sin(p.x*6))+sin(p.x*12+p.y*7)*0.45;
        uv += float2(grain-0.5,grain-0.5+ripple)*\(water ? "0.017":"0.004");
        constexpr sampler smp(filter::linear, address::clamp_to_edge);
        float3 refl = mirrorMap.sample(smp,uv).rgb;
        float strength = \(water ? "0.39" : road ? (night ? "0.66":"0.29") : (night ? "0.36":"0.13"));
        float row = abs(p.x-9.4+0.12*sin(p.y*5.0));
        float pools = exp(-1.5*row)*(exp(-0.39*abs(p.y-2.0))+0.45*exp(-abs(p.y+5.0)));
        float lamp = exp(-2.4*length(float2(sin((p.x+2.25)*1.62),p.y-6.88)));
        float3 spill = float3(1.0,0.47,0.17)*lamp+float3(0.48,0.016,0.17)*pools;
        refl += spill*\(night ? "1.45":"0.12");
        float wet = strength * saturate(0.11+patch*0.26+grain*0.95);
        _output.color.rgb = _output.color.rgb*(0.65+grain*0.42-wet*0.48)+refl*wet;
        """]
        m.setValue(SCNMaterialProperty(contents:reflection),forKey:"mirrorMap")
    }
}

func facade() {
    for i in 0...3 {
        let x = CGFloat(i)*2.72-2
        for y:CGFloat in [1.5,4.5] {
            for s:CGFloat in [-1,1] {
                box(x+s*0.51,y-0.2,-3.87,0.06,2.48,0.12,ivory)
                box(x+1.43+s*0.81,y,-3.86,0.065,1.55,0.12,ivory)
                box(x+1.43,y+s*0.77,-3.84,1.7,0.075,0.22,ivory)
            }
            box(x,y+1.03,-3.87,1.1,0.07,0.12,ivory)
            box(x+0.33,y-0.35,-3.865,0.14,0.32,0.04,0xa8824d)
            box(x,y+0.37,-3.86,0.3,0.14,0.04,0xc3a775)
            box(x-0.63,y+0.45,-3.81,0.22,0.47,0.14,0x6f492f)
            add(SCNSphere(radius:0.14),V(x-0.63,y+0.45,-3.66),-0xffe1a0)
        }
    }
    // Recessed lobby entry with brass handles and tiled threshold
    box(-6,1.3,5.37,2.04,2.6,0.11,0x654435)
    for s:CGFloat in [-1,1] {
        box(-6+s*0.49,1.32,5.44,0.91,2.39,0.06,0x462e29)
        box(-6+s*0.12,1.2,5.53,0.04,0.61,0.06,0xf9c883)
        box(-6+s*1.06,1.35,5.42,0.12,2.68,0.24,ivory)

    }
    for i in -5...5 {for j in 0...4 {
        box(-6+CGFloat(i)*0.24,0.02,5.46+CGFloat(j)*0.24,0.238,0.04,0.238,(i+j)%2==0 ? ivory : 0x887976)
    }}

}

// Batch the garden into folded leaf and flower meshes by pigment.
func garden() {
    var batches = [Int:[V]]()
    func plant(_ x:CGFloat,_ y:CGFloat,_ z:CGFloat,_ radius:CGFloat,_ flowers:Bool) {
        for _ in 0..<350 {
            let a = rand()*6.283, r = radius*sqrt(rand()), t = rand()*6.283
            let px = x+r*cos(a), pz = z+r*sin(a), py = y+radius*(1.45-r/radius*0.78)*rand()
            let bloom = flowers && py > y+0.67*radius && rand()<0.64
            let c = (bloom ? [-0x901036,-0xb01955,0xef125c] : [0x24451f,0x487329,0x183725,0x709136,0x315f30])[Int(rand()*(bloom ? 3:5))]
            let l = bloom ? 0.16 : 0.18+rand()*0.25
            let base = V(px,py,pz), tip = V(px+l*cos(t),py+l*(rand()-0.25),pz+l*sin(t))
            for s:CGFloat in [-1,1] {
                let mid = V((px+tip.x)/2+s*0.067*sin(t),py+0.09,(pz+tip.z)/2-s*0.067*cos(t))
                batches[c,default:[]] += s>0 ? [base,mid,tip] : [tip,mid,base]
            }
        }
    }
    for i in 0...18 {plant(-2.4+CGFloat(i)*0.55,0.12,6,0.56+rand()*0.55,i%4 != 1)}
    for i in 0...14 {plant(8.33,0,CGFloat(i)*0.78-6,0.65+rand()*0.48,i%3==0)}
    for i in 0...10 {plant(-2.85,0,CGFloat(i)*0.66-1.5,0.54,i%3==0)}
    for x:CGFloat in [-8,-4] {
        add(SCNCone(topRadius:0.43,bottomRadius:0.27,height:0.67),V(x,0.34,5.9),0xbd6d47)
        plant(x,0.65,5.9,0.57,false)
    }
    for (c,verts) in batches {
        let geo = SCNGeometry(sources:[SCNGeometrySource(vertices:verts)],elements:[SCNGeometryElement(indices:(0..<verts.count).map{Int32($0)},primitiveType:.triangles)])
        add(geo,V(),c).geometry!.firstMaterial!.isDoubleSided = true
    }
}

// Fine grain and larger weather stains stay anchored to the building.
func finishes() {
    for c in [ivory,mint,0xf6cfb8,0x8d827c,0x337d82,0x735448,0x654739,0xbd6d47,0xd5bdac] {
        let m = material(c)
        m.shaderModifiers = [.fragment:"""
        #pragma body
        float3 pos = (scn_frame.inverseViewTransform * float4(_surface.position,1)).xyz;
        float2 q = pos.xz+pos.y*float2(0.63,0.82);
        float3 warm = float3(1.0,0.51,0.18);
        float door = length(float3(sin((pos.x+2.63)*1.155)*0.9, sin((pos.y-1.95)*1.047),pos.z+3.67));
        float led = length(float2(pos.y-3.16,pos.z-5.6));
        float sign = exp(-2.3*led)*(1.0-smoothstep(2.4,3.4,abs(pos.x+6)));
        float garden = length(float3(sin((pos.x+2.25)*1.62),pos.y-0.22,pos.z-6.93));
        float3 bounced = warm*(exp(-3.2*door)+exp(-3.1*garden)*1.5)+float3(1.0,0.018,0.21)*sign*1.6;
        _output.color.rgb += bounced*\(night ? "1.0":"0.08");
        float grit = fract(43758.5*sin(dot(floor(q*114),float2(7.8,37.4))));
        float stain = sin(q.x*3+sin(q.y*8))+cos(q.y*4+sin(q.x*10))+sin(q.x*41+sin(q.y*32));
        _output.color.rgb *= (0.87+0.26*grit+0.044*stain)*mix(0.63,1.0,smoothstep(0.0,0.62,pos.y));
        """]
    }
    for c in [glass,yellow,0xb5b6ab,0xffbb37,0x142130,0xc6bfad] {
        let m = material(c)
        m.specular.contents = NSColor.white
        m.shininess = 0.5
        m.shaderModifiers = [.fragment:"""
        #pragma body
        float3 dir = reflect(normalize(_surface.position),_surface.normal);
        float rim = pow(1.0-abs(dot(normalize(_surface.position),_surface.normal)),3.0);
        _output.color.rgb += float3(0.5,0.69,0.9)*(0.006+rim*0.14+0.035*smoothstep(0.4,0.7,dir.y));
        """]
    }
    for x:CGFloat in [-7.9,-4.1] {
        add(SCNSphere(radius:0.15),V(x,2.22,5.48),-0xffcf84)
    }
    for i in 0...17 {
        let x = CGFloat(i)*0.5-2.2
        box(x,0.87,6.64,0.48,0.09,0.31,ivory,0.02)
    }
    // Tile band around the pool
    for i in 0..<34 {
        for z:CGFloat in [-0.87,4.57] {
            box(-1.95+CGFloat(i)*0.2,0.139,z,0.19,0.045,0.12,i%3==0 ? mint:0x518890)
        }
    }
    for x:CGFloat in [-2.14,4.84] {
        for i in 0..<28 {
            box(x,0.132,-0.85+CGFloat(i)*0.2,0.2,0.05,0.19,ivory)
        }
    }
    for i in 0...5 {
        let x = CGFloat(i)*2.8-6
        rod(V(x,6.26,-6.6),V(x+2.8,6.26,-6.6),0.05,glass)
        rod(V(x,6.26,-6.6),V(x,6.26,-4.7),0.05,glass)
    }
}
