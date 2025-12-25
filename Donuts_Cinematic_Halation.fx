#include "ReShade.fxh"

uniform bool EnableHalation = true;
uniform bool HalationDebug = false;

uniform float HalationStrength <
    ui_min = 0.0; ui_max = 1.0;
> = 0.25;

uniform float HalationRadius <
    ui_min = 0.5; ui_max = 3.0;
> = 1.6;

uniform float HalationWarmth <
    ui_min = 0.0; ui_max = 1.0;
> = 0.7;

float Luma(float3 c)
{
    return dot(c, float3(0.2126, 0.7152, 0.0722));
}

float4 PS_Halation(float4 pos : SV_Position, float2 uv : TexCoord) : SV_Target
{
    float3 base = tex2D(ReShade::BackBuffer, uv).rgb;
    if (!EnableHalation) return float4(base,1);

    float luma = Luma(base);

    // RELIABLE SDR highlight mask
    float highlight = saturate((luma - 0.50) * 3.5);

    if (HalationDebug)
        return float4(highlight.xxx, 1);

    float2 px = ReShade::PixelSize * HalationRadius;

    // STRONGER ENERGY SAMPLING
    float3 bleed =
        tex2D(ReShade::BackBuffer, uv + px * float2( 1,  0)).rgb +
        tex2D(ReShade::BackBuffer, uv + px * float2(-1,  0)).rgb +
        tex2D(ReShade::BackBuffer, uv + px * float2( 0,  1)).rgb +
        tex2D(ReShade::BackBuffer, uv + px * float2( 0, -1)).rgb +
        tex2D(ReShade::BackBuffer, uv + px * float2( 1,  1)).rgb +
        tex2D(ReShade::BackBuffer, uv + px * float2(-1, -1)).rgb;

    bleed /= 6.0;

    // Film warm bias
    float3 warm = float3(1.0, 0.6, 0.35);
    bleed = lerp(bleed, bleed * warm, HalationWarmth);

    float3 outColor = base + bleed * HalationStrength * highlight;

    return float4(saturate(outColor),1);
}

technique DonutsCinematicHalation
{
    pass
    {
        VertexShader = PostProcessVS;
        PixelShader  = PS_Halation;
    }
}
