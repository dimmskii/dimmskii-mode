// A player's head (client.lua): the bald face in a skin colour, hair over it in its own, facial hair over
// that in its own. The face's alpha is its skin (eyes and teeth keep their colours); the hair pictures
// are grey, their alpha where the hair is.
texture gFace;
texture gHair;
texture gBeard;
texture gMesh;
texture gOwn;
float3 gSkin = float3(1, 1, 1);
float gLight = 0.4;     // how bright the face's own plain skin is
float gSkinOn = 0;      // 1: gSkin instead of the face's own colour
float3 gHairColour = float3(1, 1, 1);
float gHairOn = 0;
float3 gBeardColour = float3(1, 1, 1);
float gBeardOn = 0;
float gOwnOn = 0;       // 1: gOwn's things, in their own colours, over it all

sampler Face = sampler_state { Texture = (gFace); MinFilter = Linear; MagFilter = Linear; MipFilter = Linear; };
sampler Hair = sampler_state { Texture = (gHair); MinFilter = Linear; MagFilter = Linear; MipFilter = Linear; };
sampler Beard = sampler_state { Texture = (gBeard); MinFilter = Linear; MagFilter = Linear; MipFilter = Linear; };
sampler Mesh = sampler_state { Texture = (gMesh); MinFilter = Linear; MagFilter = Linear; MipFilter = Linear; };
sampler Own = sampler_state { Texture = (gOwn); MinFilter = Linear; MagFilter = Linear; MipFilter = Linear; };

float4 PixelShaderFunction(float2 uv : TEXCOORD0, float4 diffuse : COLOR0) : COLOR0
{
    float4 face = tex2D(Face, uv);
    float light = dot(face.rgb, float3(0.3, 0.59, 0.11)) / gLight;
    float3 skin = saturate(light * gSkin) * 0.88 + face.rgb * 0.12; // a little of its own warmth
    float3 colour = lerp(face.rgb, skin, face.a * gSkinOn);
    float4 hair = tex2D(Hair, uv);
    colour = lerp(colour, hair.r * gHairColour, hair.a * gHairOn);
    float4 beard = tex2D(Beard, uv);
    colour = lerp(colour, beard.r * gBeardColour, beard.a * gBeardOn);
    float4 own = tex2D(Own, uv);
    colour = lerp(colour, own.rgb, own.a * gOwnOn);
    // Hair that's a piece of its own (dreadlocks) has its u coordinates 2 up, and see-through ends.
    float4 mesh = tex2D(Mesh, uv);
    float piece = step(1.5, uv.x);
    colour = lerp(colour, mesh.r * gHairColour, piece);
    clip(lerp(1, mesh.a - 0.4, piece));
    return float4(colour, 1) * diffuse;
}

technique head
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
