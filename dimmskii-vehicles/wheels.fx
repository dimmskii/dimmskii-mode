// A car's wheels in another colour (look_client.lua): the rim's metal takes it, shaded as it was; the
// dark parts (the tyre, gaps, nuts) stay dark.
texture gTexture0 < string textureState = "0,Texture"; >;
float3 gWheel = float3(1, 1, 1);

sampler Sampler0 = sampler_state
{
    Texture = (gTexture0);
};

float4 PixelShaderFunction(float2 uv : TEXCOORD0, float4 diffuse : COLOR0) : COLOR0
{
    float4 tex = tex2D(Sampler0, uv);
    float high = max(tex.r, max(tex.g, tex.b));
    float rim = smoothstep(0.12, 0.4, high);
    float3 colour = lerp(tex.rgb, saturate(gWheel * high * 1.3), rim);
    return float4(colour, tex.a) * diffuse;
}

technique wheels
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
