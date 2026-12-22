import SceneKit
import Cocoa

let assetRoot = URL(fileURLWithPath:FileManager.default.currentDirectoryPath).appendingPathComponent("Scene/Palma/Assets")

func texture(_ file:String) -> NSImage {
    guard let image = NSImage(contentsOf:assetRoot.appendingPathComponent(file)) else { fatalError("Missing texture: "+file) }
    return image
}

func landscaping() throws {
    func variants(_ name:String) throws -> [SCNGeometry] {
        let url = assetRoot.appendingPathComponent("\(name)/\(name).usd")
        let model = try SCNScene(url:url,options:nil)
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.isDoubleSided = true
        let path = "\(name)/textures/\(name)_"
        m.diffuse.contents = texture(path+"diff_1k.jpg")
        m.normal.contents = texture(name+"/nor_gl.jpg")
        m.roughness.contents = texture(name+"/Rough.jpg")
        m.shaderModifiers = [.fragment:"""
        #pragma arguments
        texture2d<float> cutout;
        #pragma body
        constexpr sampler leafSampler(filter::linear);
        if (cutout.sample(leafSampler,_surface.diffuseTexcoord).r < 0.34) discard_fragment();
        """]
        m.setValue(SCNMaterialProperty(contents:texture(path+"alpha_1k.png")),forKey:"cutout")
        var result = [SCNGeometry]()
        model.rootNode.enumerateChildNodes { node,_ in
            guard let geo = node.geometry else {return}
            geo.materials = [m]
            result.append(geo)
        }
        print(name,result.count,result.first!.boundingBox)
        return result
    }
    let a = try variants("anthurium_botany_01")
    let b = try variants("calathea_orbifolia_01")
    let f = try variants("fern_02")
    func plant(_ set:[SCNGeometry],_ x:CGFloat,_ y:CGFloat,_ z:CGFloat,_ height:CGFloat) {
        let g = set[Int(rand()*CGFloat(set.count))]
        let node = SCNNode(geometry:g)
        let (lo,hi) = g.boundingBox
        let scale = height / (hi.z-lo.z)
        node.scale = V(scale,scale,scale)
        node.eulerAngles = V(-.pi/2,rand()*6.28,0)
        node.position = V(x,y,z)
        root.addChildNode(node)
    }
    for x:CGFloat in [-8,-4] {plant(b,x,0.66,5.9,1.14)}
    for i in 0..<9 {
        plant(i%3==0 ? b:a,-2.94,0,CGFloat(i)*0.82-1.7,0.92+rand()*0.94)
        plant(i%2==0 ? b:a,8.38,0,CGFloat(i)*1.26-5,1.2+rand()*0.88)
    }
    for i in 0..<20 {
        plant(f,-2.54+CGFloat(i)*0.51,0,6.87,0.26+rand()*0.24)
        if i%3==0 {plant(a,CGFloat(i)*0.51-2.35,0.26,6.13,1.09)}
    }
    for x:CGFloat in [-2.7,1.12,4.9] {plant(b,x,0,-3.2,1.42)}
}

// Meter-scaled planar mapping keeps texel size independent of box dimensions.
func scannedSurfaces() {
    func coat(_ m:SCNMaterial,_ name:String,_ meters:CGFloat,_ gain:CGFloat) {
        m.lightingModel = .physicallyBased
        m.normal.contents = texture(name+"/nor_gl.jpg")
        m.normal.intensity = 0.68
        m.roughness.contents = texture(name+"/Rough.jpg")
        var mods = m.shaderModifiers ?? [:]
        mods[.geometry] = """
        #pragma body
        float3 world = (scn_node.modelTransform * _geometry.position).xyz;
        float3 axis = abs(_geometry.normal);
        float2 uv = axis.y > 0.6 ? world.xz : (axis.x > 0.6 ? world.zy : world.xy);
        _geometry.texcoords[0] = fract(uv / \(meters));
        """
        mods[.surface] = """
        #pragma arguments
        texture2d<float> albedo;
        #pragma body
        constexpr sampler tile(filter::linear,address::repeat);
        float3 pigment = albedo.sample(tile,_surface.diffuseTexcoord).rgb;
        _surface.diffuse.rgb *= clamp(pigment*\(gain),float3(0.24),float3(1.75));
        """
        m.shaderModifiers = mods
        m.setValue(SCNMaterialProperty(contents:texture(name+"/Diffuse.jpg")),forKey:"albedo")
    }
    coat(street.geometry!.firstMaterial!,"asphalt_02",4.5,8)
    coat(material(0xd5bdac),"concrete_tiles_02",3,2.6)
    for c in [0x735448,0x654739] {coat(material(c),"palm_bark",1.25,5)}
    for c in [0xf6cfb8,mint,0x8d827c] {coat(material(c),"white_plaster_02",2,1.6)}
}
