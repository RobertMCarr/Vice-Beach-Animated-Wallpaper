import Cocoa
import SceneKit
import simd

// Bake one diffuse bounce from the two inward-facing walls to the
// horizontal receivers. The L-shaped courtyard has a clear line of sight
// between these planes. Fine occluders are left to screen-space AO.
func courtyardBounce() -> CGImage {
    typealias RGB = SIMD3<Float>
    let side = 256
    var texels = [UInt8](repeating:255,count:side*side*4)
    struct Patch {
        var center,normal,radiance:RGB
    }
    var patches = [Patch]()
    for i in 0..<12 {
        for j in 0..<6 {
            let x = Float(i)-3, y = Float(j)+0.5
            let warm = RGB(1,0.52,0.23)
            let back = night ? warm*(j%3==1 ? 0.49:0.12) : RGB(0.32,0.42,0.36)
            patches.append(Patch(center:RGB(x,y,-3.88),normal:RGB(0,0,1),radiance:back))
            if i<9 {
                let sideLight = night ? warm*(j%3==1 ? 0.45:0.16) : RGB(0.37,0.29,0.25)
                patches.append(Patch(center:RGB(-3.43,y,x),normal:RGB(1,0,0),radiance:sideLight))
            }
        }
    }
    for j in 0..<side {
        for i in 0..<side {
            let receiver = RGB((Float(i)+0.5)/16-6,0,(Float(j)+0.5)/16-6)
            var sum = RGB.zero
            for patch in patches {
                let d = patch.center-receiver
                let r2 = simd_length_squared(d)
                let weight = max(0,-simd_dot(d,patch.normal))*d.y/(Float.pi*r2*r2+0.35)
                sum += patch.radiance*weight
            }
            for k in 0..<3 { texels[4*(j*side+i)+k] = UInt8(min(255,255*sqrt(sum[k]))) }
        }
    }
    return CGImage(width:side,height:side,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:side*4,
        space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.noneSkipLast.rawValue),
        provider:CGDataProvider(data:Data(texels) as CFData)!,decode:nil,shouldInterpolate:true,intent:.defaultIntent)!
}

func bakeDeck() {
    let deck = material(0xd5bdac)
    var mods = deck.shaderModifiers!
    mods[.fragment] = mods[.fragment]!.replacingOccurrences(of:"#pragma arguments",with:"#pragma arguments\ntexture2d<float> bounce;") + """

    float2 st = (p+6.0)/16.0;
    float3 incoming = bounce.sample(smp,st).rgb;
    float mask = smoothstep(-3.55,-3.22,p.x)*smoothstep(-4.0,-3.65,p.y);
    _output.color.rgb += incoming * mask * 0.54;
    """
    deck.shaderModifiers = mods
    deck.setValue(SCNMaterialProperty(contents:courtyardBounce()),forKey:"bounce")
}
