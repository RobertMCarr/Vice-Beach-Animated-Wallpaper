import SceneKit

func details() {
    // Blinds behind the window grid, with pools of light from individual rooms.
    material(0x774836).shaderModifiers = [.fragment:"""
    #pragma body
    float3 v = (scn_frame.inverseViewTransform*float4(_surface.position,1)).xyz;
    float2 q = float2(v.x+v.z,v.y);
    float slat = fract(q.y*9);
    float fold = sin(q.x*31+sin(q.x*17));
    float fall = exp(-1.6*pow(abs(sin(q.x*1.3)),2.0)-1.8*abs(fract(q.y/3)-0.48));
    float3 indoor = float3(1.45,0.61,0.19)*fall*(0.8+0.2*fold);
    _output.color.rgb = (float3(0.039,0.031,0.03)+indoor*\(night ? "1.0":"0.24"))*(0.42+0.58*smoothstep(0.0,0.25,slat));
    """]
    for i in 0...5 {
        let x = CGFloat(i)*1.94-2.25
        box(x,0.65,6.64,0.22,1.32,0.34,ivory,0.025)
        box(x,1.32,6.64,0.3,0.08,0.42,mint)
        add(SCNSphere(radius:0.079),V(x,0.22,6.92),night ? -0xffd378 : ivory)
    }
    for i in 0...31 {
        let x = CGFloat(i)*0.3-2.1
        box(x,1.02,6.64,0.065,0.31,0.16,ivory)
        for s:CGFloat in [-1,1] {
            box(x,0.65,6.65,0.043,0.35,0.14,ivory).eulerAngles.z = s*0.71
        }
    }
    box(2.6,1.2,6.64,9.95,0.085,0.26,ivory)
    for z:CGFloat in [-6,-3,0,3,6] {
        box(7.9,0.6,z,0.32,1.2,0.32,ivory)
        box(7.9,1.23,z,0.42,0.1,0.42,mint)
    }
    box(7.9,0.5,0,0.14,1,12,ivory)
    // Road paint, curb stones and drain
    for x:CGFloat in [-7.4,-1.6,4.2] {box(x,-0.145,8.43,0.085,0.012,2.77,ivory)}
    box(-1.6,-0.145,9.79,11.7,0.012,0.08,ivory)
    for i in -12...8 {box(CGFloat(i),-0.075,6.99,0.986,0.16,0.2,0x988675,0.024)}
    for i in -10...6 {box(8.97,-0.075,CGFloat(i),0.2,0.16,0.986,0x988675,0.024)}
    for i in 0...16 {box(2+CGFloat(i)*0.065,-0.143,7.31,0.042,0.02,0.37,0x110f18)}
    // Poolside cafe table and bent metal chair frames
    let table = V(-0.64,0.77,-1.96)
    add(SCNCylinder(radius:0.54,height:0.06),table,0xd5af81)
    rod(V(table.x,0,table.z),table,0.05,ivory)
    for x:CGFloat in [-1.51,0.23] {
        add(SCNCylinder(radius:0.31,height:0.065),V(x,0.44,-1.96),0xc69a61)
        for z:CGFloat in [-2.18,-1.74] {
            for dx:CGFloat in [-0.19,0.19] {
                rod(V(x+dx,0,z),V(x+dx,dx*x>0 ? 0.91 : 0.44,z),0.021,ivory)
            }
        }
        for h:CGFloat in [0.7,0.79,0.89] {
            let a = x+(x>0 ? 0.19 : -0.19)
            rod(V(a,h,-2.18),V(a,h,-1.74),0.03,ivory)
        }
    }
}

func glazing() {
    // Vary transmitted light across the lobby glazing and add brass kick plates.
    material(0x462e29).shaderModifiers = [.fragment:"""
    #pragma body
    float3 p = (scn_frame.inverseViewTransform*float4(_surface.position,1)).xyz;
    float x = p.x+6;
    float stripe = smoothstep(0.04,0.07,abs(sin(4.6*x+0.22)));
    float light = exp(-1.4*distance(float2(x,p.y),float2(-0.25,1.96)));
    float desk = smoothstep(0.78,0.79,p.y)+0.44*step(p.y,0.44);
    float3 inside = float3(1.18,0.48,0.16)*(light+0.12*desk)*stripe;
    _output.color.rgb = float3(0.05,0.039,0.029)+inside*\(night ? "1.2":"0.38");
    """]
    for s:CGFloat in [-1,1] {
        box(-6+s*0.49,0.22,5.49,0.91,0.17,0.028,0x996836)
        box(-6+s*0.49,2.14,5.49,0.91,0.045,0.028,0x996836)
    }
    for c in [0x142130,0xffbb37] {
        let m = material(c)
        let modifier = m.shaderModifiers![.fragment]!
        m.shaderModifiers = [.fragment:modifier+"""
        
        float3 v = (scn_frame.inverseViewTransform*float4(_surface.position,1)).xyz;
        float u = v.x+0.6*v.z;
        float band = exp(-6.0*abs(u-0.72+0.06*sin(v.z*20)));
        float sky = smoothstep(0.55,1.45,v.y);
        _output.color.rgb += sky*(float3(0.05,0.075,0.135)+float3(1,0.14,0.34)*band*\(night ? "0.38":"0.16"));
        """]
    }
    // Shallow water uplights along the far wall.
    for x:CGFloat in [-1.25,1.35,3.95] {
        add(SCNSphere(radius:0.074),V(x,0.144,-0.71),night ? -0xc6ffef : ivory)
    }
}
