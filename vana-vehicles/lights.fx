// A car's lights in other colours (look_client.lua), over the shared light textures
// (vehiclelights128, vehiclelightson128): one picture holds every lamp, so each is told by its colour.
// Red glass is a tail light, near-white glass a lit headlight; orange indicators stay as they are.
texture gTexture0 < string textureState = "0,Texture"; >;
float3 gTail = float3(1, 0, 0);
float3 gHead = float3(1, 1, 1);
float gTailOn = 0; // 1: recolour the red glass
float gHeadOn = 0; // 1: recolour the white (the lit texture only)

sampler Sampler0 = sampler_state
{
    Texture = (gTexture0);
};

float4 PixelShaderFunction(float2 uv : TEXCOORD0, float4 diffuse : COLOR0) : COLOR0
{
    float4 tex = tex2D(Sampler0, uv);
    float high = max(tex.r, max(tex.g, tex.b));
    float low = min(tex.r, min(tex.g, tex.b));
    float red = smoothstep(0.5, 0.7, (tex.r - max(tex.g, tex.b)) / (high + 0.001)) * gTailOn;
    float white = smoothstep(0.5, 0.25, (high - low) / (high + 0.001)) * gHeadOn;
    float3 colour = lerp(tex.rgb, gHead * high, white);
    colour = lerp(colour, saturate(gTail * high * 1.3), red);
    return float4(colour, tex.a) * diffuse;
}

technique lights
{
    pass P0
    {
        PixelShader = compile ps_2_0 PixelShaderFunction();
    }
}

technique fallback
{
    pass P0
    {
    }
}
