// A player's upper body (client.lua): the game has pasted the shirt over our grey body, whose alpha is a
// marker (config `body`); cloth comes with its own. Where the marker is left, it's skin, and takes
// the skin colour.
texture gTexture0 < string textureState = "0,Texture"; >;
float3 gSkin = float3(1, 1, 1);
float gMarker = 0.125;
float gGrey = 0.7;
float gShow = 0; // 1: what's taken for skin in green (testing)

sampler Body = sampler_state
{
    Texture = (gTexture0);
};

float4 PixelShaderFunction(float2 uv : TEXCOORD0, float4 diffuse : COLOR0) : COLOR0
{
    float4 tex = tex2D(Body, uv);
    float skin = 1 - saturate((tex.a - gMarker) / (1 - gMarker));
    float3 colour = lerp(tex.rgb, saturate(tex.rgb / gGrey * gSkin), skin);
    colour = lerp(colour, float3(0, 1, 0), skin * gShow * 0.8);
    return float4(colour, 1) * diffuse;
}

technique body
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
