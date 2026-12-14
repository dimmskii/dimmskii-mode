// A beard that's a piece of its own (client.lua): its grey picture in the beard's colour, with
// see-through ends.
texture gBeard;
float3 gBeardColour = float3(1, 1, 1);

sampler Beard = sampler_state { Texture = (gBeard); MinFilter = Linear; MagFilter = Linear; MipFilter = Linear; };

float4 PixelShaderFunction(float2 uv : TEXCOORD0, float4 diffuse : COLOR0) : COLOR0
{
    float4 beard = tex2D(Beard, uv);
    clip(beard.a - 0.4);
    return float4(beard.r * gBeardColour, 1) * diffuse;
}

technique beard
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
